#import <Foundation/Foundation.h>
#import <CoreAudio/CoreAudio.h>
#import <AudioToolbox/AudioToolbox.h>
#import <AudioUnit/AudioUnit.h>
#include <os/lock.h>

#include <atomic>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <vector>

#include "ds5_haptics_mac.h"

namespace {

static constexpr double kSampleRate = 48000.0;
static constexpr int kMaxVoices = 16;
static constexpr int kMaxCurvePoints = 48;
static constexpr float kTwoPi = 6.28318530717958647692f;
static constexpr uint32_t kRingCapacity = 16384; // power of 2

inline float clampf(float v, float lo, float hi) {
	return v < lo ? lo : (v > hi ? hi : v);
}

inline float soft_clip(float sample) {
	if (sample > 1.5f) return 1.0f;
	if (sample < -1.5f) return -1.0f;
	return sample / (1.0f + fabsf(sample) * 0.35f);
}

struct HapticPoint {
	float time;
	float value;
};

struct HapticVoice {
	int active = 0;
	int device_id = 0;
	uint64_t serial = 0;
	uint64_t start_frame = 0;
	float phase = 0.0f;
	float intensity = 1.0f;
	float left_gain = 1.0f;
	float right_gain = 1.0f;
	float pitch_scale = 1.0f;
	int amplitude_count = 0;
	int frequency_count = 0;
	HapticPoint amplitude[kMaxCurvePoints];
	HapticPoint frequency[kMaxCurvePoints];
};

static float interpolate_points(const HapticPoint *points, int count, float time, float fallback) {
	if (points == nullptr || count <= 0) return fallback;
	if (time <= points[0].time) return points[0].value;
	for (int i = 1; i < count; ++i) {
		if (time <= points[i].time) {
			float span = points[i].time - points[i - 1].time;
			if (span <= 0.000001f) return points[i].value;
			float alpha = (time - points[i - 1].time) / span;
			return points[i - 1].value + (points[i].value - points[i - 1].value) * alpha;
		}
	}
	return points[count - 1].value;
}

struct SpeakerRing {
	float mono[kRingCapacity];
	std::atomic<uint32_t> write_pos{0};
	std::atomic<uint32_t> read_pos{0};

	void clear() {
		read_pos.store(write_pos.load(std::memory_order_relaxed), std::memory_order_release);
	}

	void push(float s) {
		uint32_t w = write_pos.load(std::memory_order_relaxed);
		uint32_t r = read_pos.load(std::memory_order_acquire);
		if ((w - r) >= kRingCapacity - 1) {
			return;
		}
		mono[w & (kRingCapacity - 1)] = s;
		write_pos.store(w + 1, std::memory_order_release);
	}

	bool pop(float &s) {
		uint32_t r = read_pos.load(std::memory_order_relaxed);
		uint32_t w = write_pos.load(std::memory_order_acquire);
		if (r == w) {
			return false;
		}
		s = mono[r & (kRingCapacity - 1)];
		read_pos.store(r + 1, std::memory_order_release);
		return true;
	}
};

class Mac4ChEngine {
public:
	static Mac4ChEngine &instance() {
		static Mac4ChEngine s_inst;
		return s_inst;
	}

	int open_haptics(int device_id) {
		(void)device_id;
		if (!ensure_audio_unit()) return 0;
		haptics_opened_ = true;
		return 1;
	}

	int is_haptics_available(int device_id) {
		(void)device_id;
		return (audio_active_.load(std::memory_order_acquire) && haptics_opened_) ? 1 : 0;
	}

	int play_haptic(int device_id,
					const float *amplitude_points, int amplitude_count,
					const float *frequency_points, int frequency_count,
					float intensity, float left_gain, float right_gain, float pitch_scale) {
		if (!audio_active_.load(std::memory_order_acquire) || !haptics_opened_
			|| amplitude_points == nullptr || amplitude_count < 2) {
			return 0;
		}
		if (amplitude_count > kMaxCurvePoints) amplitude_count = kMaxCurvePoints;
		if (frequency_count > kMaxCurvePoints) frequency_count = kMaxCurvePoints;

		os_unfair_lock_lock(&voice_lock_);
		int slot = -1;
		uint64_t oldest_serial = UINT64_MAX;
		for (int i = 0; i < kMaxVoices; ++i) {
			if (!voices_[i].active) {
				slot = i;
				break;
			}
			if (voices_[i].serial < oldest_serial) {
				oldest_serial = voices_[i].serial;
				slot = i;
			}
		}
		HapticVoice &v = voices_[slot];
		memset(&v, 0, sizeof(v));
		v.active = 1;
		v.device_id = device_id;
		v.serial = ++voice_serial_;
		v.start_frame = rendered_frames_.load(std::memory_order_acquire);
		v.intensity = clampf(intensity, 0.0f, 1.5f);
		v.left_gain = left_gain < 0.0f ? 0.0f : left_gain;
		v.right_gain = right_gain < 0.0f ? 0.0f : right_gain;
		v.pitch_scale = clampf(pitch_scale, 0.5f, 2.0f);
		v.amplitude_count = amplitude_count;
		v.frequency_count = frequency_count;
		for (int i = 0; i < amplitude_count; ++i) {
			v.amplitude[i].time = amplitude_points[i * 2];
			v.amplitude[i].value = amplitude_points[i * 2 + 1];
		}
		for (int i = 0; i < frequency_count; ++i) {
			v.frequency[i].time = frequency_points[i * 2];
			v.frequency[i].value = frequency_points[i * 2 + 1];
		}
		os_unfair_lock_unlock(&voice_lock_);
		return 1;
	}

	void stop_haptics(int device_id) {
		os_unfair_lock_lock(&voice_lock_);
		for (int i = 0; i < kMaxVoices; ++i) {
			if (device_id < 0 || voices_[i].device_id == device_id) {
				memset(&voices_[i], 0, sizeof(voices_[i]));
			}
		}
		os_unfair_lock_unlock(&voice_lock_);
	}

	void close_haptics(int device_id) {
		stop_haptics(device_id);
		if (device_id < 0) {
			haptics_opened_ = false;
			if (!speaker_opened_) close_audio();
		}
	}

	int open_speaker(int src_rate) {
		if (src_rate >= 8000 && src_rate <= 192000) {
			src_mix_rate_ = (double)src_rate;
		} else {
			src_mix_rate_ = 48000.0;
		}
		if (!ensure_audio_unit()) return 0;
		speaker_opened_ = true;
		return 1;
	}

	int is_speaker_open() const {
		return (audio_active_.load(std::memory_order_acquire) && speaker_opened_) ? 1 : 0;
	}

	int write_speaker(const float *stereo, int frames, float vol) {
		if (!audio_active_.load(std::memory_order_acquire) || !speaker_opened_
			|| stereo == nullptr || frames < 1) {
			return 0;
		}
		float v = clampf(vol, 0.0f, 2.0f);
		double ratio = kSampleRate / src_mix_rate_;
		if (std::fabs(ratio - 1.0) < 0.005) {
			for (int i = 0; i < frames; ++i) {
				float m = (stereo[i * 2] + stereo[i * 2 + 1]) * 0.5f * v;
				ring_.push(clampf(m, -1.0f, 1.0f));
			}
		} else {
			int dst_frames = (int)((double)frames * ratio) + 1;
			for (int j = 0; j < dst_frames; ++j) {
				double src_pos = (double)j / ratio;
				int idx = (int)src_pos;
				float frac = (float)(src_pos - (double)idx);
				float ma = idx < frames ? (stereo[idx * 2] + stereo[idx * 2 + 1]) * 0.5f * v : 0.0f;
				float mb = (idx + 1 < frames) ? (stereo[(idx + 1) * 2] + stereo[(idx + 1) * 2 + 1]) * 0.5f * v : ma;
				ring_.push(clampf(ma + (mb - ma) * frac, -1.0f, 1.0f));
			}
		}
		return 1;
	}

	void close_speaker() {
		speaker_opened_ = false;
		ring_.clear();
		if (!haptics_opened_) close_audio();
	}

private:
	Mac4ChEngine() = default;
	~Mac4ChEngine() { close_audio(); }

	AudioDeviceID find_dualsense_4ch_device() {
		AudioObjectPropertyAddress prop = {
			kAudioHardwarePropertyDevices,
			kAudioObjectPropertyScopeGlobal,
			kAudioObjectPropertyElementMain
		};
		UInt32 dataSize = 0;
		if (AudioObjectGetPropertyDataSize(kAudioObjectSystemObject, &prop, 0, nullptr, &dataSize) != noErr || dataSize == 0) {
			return kAudioObjectUnknown;
		}
		int devCount = (int)(dataSize / sizeof(AudioDeviceID));
		std::vector<AudioDeviceID> devs(devCount);
		if (AudioObjectGetPropertyData(kAudioObjectSystemObject, &prop, 0, nullptr, &dataSize, devs.data()) != noErr) {
			return kAudioObjectUnknown;
		}

		for (AudioDeviceID dev : devs) {
			CFStringRef nameRef = nullptr;
			AudioObjectPropertyAddress nameAddr = {
				kAudioObjectPropertyName,
				kAudioObjectPropertyScopeGlobal,
				kAudioObjectPropertyElementMain
			};
			UInt32 nameSz = sizeof(CFStringRef);
			if (AudioObjectGetPropertyData(dev, &nameAddr, 0, nullptr, &nameSz, &nameRef) != noErr || !nameRef) {
				continue;
			}
			NSString *name = (__bridge_transfer NSString *)nameRef;
			bool nameMatch = ([name rangeOfString:@"DualSense" options:NSCaseInsensitiveSearch].location != NSNotFound) ||
							 ([name rangeOfString:@"Wireless Controller" options:NSCaseInsensitiveSearch].location != NSNotFound);
			if (!nameMatch) continue;

			AudioObjectPropertyAddress cfgAddr = {
				kAudioDevicePropertyStreamConfiguration,
				kAudioDevicePropertyScopeOutput,
				kAudioObjectPropertyElementMain
			};
			UInt32 cfgSz = 0;
			if (AudioObjectGetPropertyDataSize(dev, &cfgAddr, 0, nullptr, &cfgSz) != noErr || cfgSz == 0) {
				continue;
			}
			std::vector<uint8_t> cfgBuf(cfgSz);
			AudioBufferList *abl = reinterpret_cast<AudioBufferList *>(cfgBuf.data());
			if (AudioObjectGetPropertyData(dev, &cfgAddr, 0, nullptr, &cfgSz, abl) != noErr) {
				continue;
			}
			UInt32 totalCh = 0;
			for (UInt32 b = 0; b < abl->mNumberBuffers; ++b) {
				totalCh += abl->mBuffers[b].mNumberChannels;
			}
			if (totalCh >= 4) {
				fprintf(stderr, "[DS5-MAC] Found 4ch DualSense audio device: %s (channels=%u)\n",
						[name UTF8String], (unsigned)totalCh);
				return dev;
			}
		}
		return kAudioObjectUnknown;
	}

	bool ensure_audio_unit() {
		if (audio_active_.load(std::memory_order_acquire) && audio_unit_) return true;

		AudioDeviceID targetDev = find_dualsense_4ch_device();
		if (targetDev == kAudioObjectUnknown) {
			return false;
		}

		AudioComponentDescription desc = {};
		desc.componentType = kAudioUnitType_Output;
		desc.componentSubType = kAudioUnitSubType_HALOutput;
		desc.componentManufacturer = kAudioUnitManufacturer_Apple;
		AudioComponent comp = AudioComponentFindNext(nullptr, &desc);
		if (!comp) return false;

		AudioUnit au = nullptr;
		if (AudioComponentInstanceNew(comp, &au) != noErr || !au) return false;

		UInt32 enableIO = 1;
		AudioUnitSetProperty(au, kAudioOutputUnitProperty_EnableIO, kAudioUnitScope_Output, 0, &enableIO, sizeof(enableIO));
		UInt32 disableInput = 0;
		AudioUnitSetProperty(au, kAudioOutputUnitProperty_EnableIO, kAudioUnitScope_Input, 1, &disableInput, sizeof(disableInput));

		if (AudioUnitSetProperty(au, kAudioOutputUnitProperty_CurrentDevice, kAudioUnitScope_Global, 0, &targetDev, sizeof(targetDev)) != noErr) {
			AudioComponentInstanceDispose(au);
			return false;
		}

		AudioStreamBasicDescription asbd = {};
		asbd.mSampleRate = kSampleRate;
		asbd.mFormatID = kAudioFormatLinearPCM;
		asbd.mFormatFlags = kAudioFormatFlagIsFloat | kAudioFormatFlagIsPacked;
		asbd.mFramesPerPacket = 1;
		asbd.mChannelsPerFrame = 4;
		asbd.mBitsPerChannel = 32;
		asbd.mBytesPerFrame = 4 * sizeof(float);
		asbd.mBytesPerPacket = asbd.mBytesPerFrame;

		if (AudioUnitSetProperty(au, kAudioUnitProperty_StreamFormat, kAudioUnitScope_Input, 0, &asbd, sizeof(asbd)) != noErr) {
			AudioComponentInstanceDispose(au);
			return false;
		}

		AURenderCallbackStruct cb = {};
		cb.inputProc = &Mac4ChEngine::render_callback;
		cb.inputProcRefCon = this;
		if (AudioUnitSetProperty(au, kAudioUnitProperty_SetRenderCallback, kAudioUnitScope_Input, 0, &cb, sizeof(cb)) != noErr) {
			AudioComponentInstanceDispose(au);
			return false;
		}

		if (AudioUnitInitialize(au) != noErr) {
			AudioComponentInstanceDispose(au);
			return false;
		}

		rendered_frames_.store(0, std::memory_order_release);
		if (AudioOutputUnitStart(au) != noErr) {
			AudioUnitUninitialize(au);
			AudioComponentInstanceDispose(au);
			return false;
		}

		audio_unit_ = au;
		audio_active_.store(true, std::memory_order_release);
		return true;
	}

	void close_audio() {
		audio_active_.store(false, std::memory_order_release);
		if (audio_unit_) {
			AudioOutputUnitStop(audio_unit_);
			AudioUnitUninitialize(audio_unit_);
			AudioComponentInstanceDispose(audio_unit_);
			audio_unit_ = nullptr;
		}
		ring_.clear();
		stop_haptics(-1);
	}

	static OSStatus render_callback(void *inRefCon,
									AudioUnitRenderActionFlags *ioActionFlags,
									const AudioTimeStamp *inTimeStamp,
									UInt32 inBusNumber,
									UInt32 inNumberFrames,
									AudioBufferList *ioData) {
		(void)ioActionFlags; (void)inTimeStamp; (void)inBusNumber;
		Mac4ChEngine *self = static_cast<Mac4ChEngine *>(inRefCon);
		if (!ioData || ioData->mNumberBuffers == 0) return noErr;
		float *out = static_cast<float *>(ioData->mBuffers[0].mData);
		if (!out) return noErr;

		std::vector<float> hap_l(inNumberFrames, 0.0f);
		std::vector<float> hap_r(inNumberFrames, 0.0f);

		os_unfair_lock_lock(&self->voice_lock_);
		uint64_t base_frame = self->rendered_frames_.load(std::memory_order_relaxed);
		for (int i = 0; i < kMaxVoices; ++i) {
			HapticVoice &v = self->voices_[i];
			if (!v.active || v.amplitude_count <= 0) continue;
			float duration = v.amplitude[v.amplitude_count - 1].time;
			for (UInt32 f = 0; f < inNumberFrames; ++f) {
				uint64_t abs_frame = base_frame + (uint64_t)f;
				if (abs_frame < v.start_frame) continue;
				float t = (float)(abs_frame - v.start_frame) / (float)kSampleRate;
				if (t >= duration) {
					v.active = 0;
					break;
				}
				float amp = interpolate_points(v.amplitude, v.amplitude_count, t, 0.0f);
				float freq_val = interpolate_points(v.frequency, v.frequency_count, t, 0.5f);
				float hz = clampf((60.0f + freq_val * 150.0f) * v.pitch_scale, 35.0f, 260.0f);
				v.phase += kTwoPi * hz / (float)kSampleRate;
				if (v.phase >= kTwoPi) v.phase -= kTwoPi;
				float sample = std::sinf(v.phase) * amp * v.intensity;
				hap_l[f] += sample * v.left_gain;
				hap_r[f] += sample * v.right_gain;
			}
		}
		os_unfair_lock_unlock(&self->voice_lock_);

		for (UInt32 f = 0; f < inNumberFrames; ++f) {
			float spk_mono = 0.0f;
			self->ring_.pop(spk_mono);
			out[f * 4 + 0] = 0.0f;
			out[f * 4 + 1] = spk_mono;
			out[f * 4 + 2] = soft_clip(hap_l[f]);
			out[f * 4 + 3] = soft_clip(hap_r[f]);
		}

		self->rendered_frames_.fetch_add(inNumberFrames, std::memory_order_release);
		return noErr;
	}

	AudioUnit audio_unit_ = nullptr;
	std::atomic<bool> audio_active_{false};
	bool speaker_opened_ = false;
	bool haptics_opened_ = false;
	double src_mix_rate_ = 48000.0;
	SpeakerRing ring_;
	os_unfair_lock voice_lock_ = OS_UNFAIR_LOCK_INIT;
	uint64_t voice_serial_ = 0;
	std::atomic<uint64_t> rendered_frames_{0};
	HapticVoice voices_[kMaxVoices];
};

} // namespace

extern "C" {

int ds5_haptics_mac_open(int device_id) {
	return Mac4ChEngine::instance().open_haptics(device_id);
}

int ds5_haptics_mac_is_available(int device_id) {
	return Mac4ChEngine::instance().is_haptics_available(device_id);
}

int ds5_haptics_mac_play(int device_id,
	const float *amplitude_points, int amplitude_count,
	const float *frequency_points, int frequency_count, float intensity,
	float left_gain, float right_gain, float pitch_scale)
{
	return Mac4ChEngine::instance().play_haptic(
		device_id, amplitude_points, amplitude_count,
		frequency_points, frequency_count, intensity,
		left_gain, right_gain, pitch_scale);
}

void ds5_haptics_mac_stop(int device_id) {
	Mac4ChEngine::instance().stop_haptics(device_id);
}

void ds5_haptics_mac_close(int device_id) {
	Mac4ChEngine::instance().close_haptics(device_id);
}

int ds5_haptics_mac_speaker_open(int src_rate) {
	return Mac4ChEngine::instance().open_speaker(src_rate);
}

int ds5_haptics_mac_speaker_write(const float *stereo, int frames, float vol) {
	return Mac4ChEngine::instance().write_speaker(stereo, frames, vol);
}

int ds5_haptics_mac_speaker_is_open(void) {
	return Mac4ChEngine::instance().is_speaker_open();
}

void ds5_haptics_mac_speaker_close(void) {
	Mac4ChEngine::instance().close_speaker();
}

}

/*
 * ds5_native.c — GDNative Plugin: DualSense Lightbar + Speaker
 * ==============================================================
 * Godot 3.x GDNative. Compile: make -f Makefile windows|macos|linux
 *
 * Lightbar (HID):
 *   DS5Native.ds5_set_lightbar(device_id, r, g, b) -> bool
 *   DS5Native.ds5_is_connected(device_id) -> bool
 *
 * Speaker (waveOut continuous streaming mixer):
 *   DS5Native.ds5_mixer_open(device_id, sample_rate) -> bool
 *   DS5Native.ds5_mixer_write(device_id, stereo_frames, volume) -> bool
 *   DS5Native.ds5_mixer_flush(device_id) -> bool
 *   DS5Native.ds5_mixer_close(device_id) -> bool
 *
 * Architecture: Godot's AudioEffectCapture delivers mixed stereo PCM
 * (PoolVector2Array).  We convert to mono int16, buffer in a ring, and
 * stream continuously through a short bounded platform queue.  No
 * per-sound reset/write — waveOut is opened ONCE, like a AAA audio sink.
 */

#include <string.h>
#include <strings.h>
#include <errno.h>
#include <stdlib.h>
#include <stdio.h>

/* Godot 3.x GDNative */
#include <gdnative_api_struct.gen.h>

/* hidapi */
#include <hidapi.h>

/* Platform audio */
#ifdef _WIN32
#include <windows.h>
#include <mmsystem.h>
#define DIRECTINPUT_VERSION 0x0800
#include <dinput.h>
#include "ds5_haptics_win.h"
#pragma comment(lib, "winmm.lib")
#elif defined(__APPLE__)
#include "ds5_haptics_mac.h"
#elif defined(__linux__)
#include <alsa/asoundlib.h>
#endif

/* ---- GDNative wrapper globals (all required by GDNATIVE_API_INIT) ---- */
const godot_gdnative_core_api_struct              *_gdnative_wrapper_api_struct = NULL;
const godot_gdnative_ext_nativescript_api_struct  *_gdnative_wrapper_nativescript_api_struct = NULL;
const godot_gdnative_ext_pluginscript_api_struct  *_gdnative_wrapper_pluginscript_api_struct = NULL;
const godot_gdnative_ext_android_api_struct       *_gdnative_wrapper_android_api_struct = NULL;
const godot_gdnative_ext_arvr_api_struct          *_gdnative_wrapper_arvr_api_struct = NULL;
const godot_gdnative_ext_videodecoder_api_struct  *_gdnative_wrapper_videodecoder_api_struct = NULL;
const godot_gdnative_ext_net_api_struct           *_gdnative_wrapper_net_api_struct = NULL;

#define CORE _gdnative_wrapper_api_struct
#define NS   _gdnative_wrapper_nativescript_api_struct

/* ---- DualSense USB ---- */
#define DS_VID            0x054C
#define DS_PID            0x0CE6
#define DS_PID_EDGE       0x0DF2
#define DS_LED_REPORT_SZ  63
#define DS_LED_RID        0x02
#define DS_MAX_DEV        16

static hid_device *ds_h[DS_MAX_DEV]   = {NULL};
static int         ds_id[DS_MAX_DEV]  = {-1,-1,-1,-1};
static char       *ds_path[DS_MAX_DEV] = {NULL};
static uint8_t     ds_led[DS_MAX_DEV][DS_LED_REPORT_SZ];
static int         g_ok = 0;

static int _open_ds(int did);

/* ---- helpers ---- */
static void _led_init(int s) {
	memset(ds_led[s], 0, DS_LED_REPORT_SZ);
	ds_led[s][0] = DS_LED_RID;   /* report ID = 0x02 */
	/* Do not mark the zeroed motor bytes as valid. SDL/Godot owns rumble;
	   setting COMPATIBLE_VIBRATION here would cancel it on every LED write. */
	ds_led[s][1] = 0x00;         /* valid_flag0: leave rumble unchanged */
	ds_led[s][2] = 0x04;         /* valid_flag1: enable lightbar (bit 2) */
	ds_led[s][45] = ds_led[s][46] = ds_led[s][47] = 128; /* white */
}

static void _led_send(int s) {
	if (!ds_h[s]) return;
	/* DualSense LED control uses Output Report, not Feature Report.
	   hid_write sends Output Reports; hid_send_feature_report may succeed
	   but the device ignores it for LED control. */
	hid_write(ds_h[s], ds_led[s], DS_LED_REPORT_SZ);
}

/* Route the normal right audio channel to the controller's internal speaker.
 * The DualSense defaults to its headphone jack even when no headset is present. */
static void _speaker_route_enable(int did) {
	int s = _open_ds(did);
	if (s < 0) return;
	ds_led[s][1] |= 0xA0;  /* speaker volume + audio control */
	ds_led[s][2] |= 0x80;  /* audio control 2 */
	ds_led[s][6] = 0x64;   /* speaker hardware volume */
	ds_led[s][8] = 0x30;   /* mute headphones, route right channel to speaker */
	ds_led[s][38] = 0x02;  /* speaker preamp gain */
	_led_send(s);
}

static int _find_slot(int did) {
	for (int i = 0; i < DS_MAX_DEV; i++)
		if (ds_id[i] == did && ds_h[i]) return i;
	return -1;
}

static void _store_ds_path(int slot, const char *path) {
	if (slot < 0 || slot >= DS_MAX_DEV || path == NULL) return;
	free(ds_path[slot]);
	size_t length = strlen(path) + 1;
	ds_path[slot] = (char *)malloc(length);
	if (ds_path[slot] != NULL) memcpy(ds_path[slot], path, length);
}

static int _open_ds_path(int logical_id, const char *path) {
	if (path == NULL) return -1;
	hid_device *h = hid_open_path(path);
	if (h == NULL) return -1;
	for (int slot = 0; slot < DS_MAX_DEV; slot++) {
		if (ds_h[slot] != NULL) continue;
		ds_h[slot] = h;
		ds_id[slot] = logical_id;
		_store_ds_path(slot, path);
		_led_init(slot);
		_led_send(slot);
		return slot;
	}
	hid_close(h);
	return -1;
}

#ifdef _WIN32
typedef struct {
	LPDIRECTINPUT8 dinput;
	int target_index;
	int dualsense_index;
	char path[MAX_PATH * 3];
	int found;
} ds_dinput_enum_context;

static BOOL CALLBACK _enum_dinput_dualsense(
	const DIDEVICEINSTANCE *instance, void *user_data)
{
	ds_dinput_enum_context *context = (ds_dinput_enum_context *)user_data;
	unsigned short vendor_id = LOWORD(instance->guidProduct.Data1);
	unsigned short product_id = HIWORD(instance->guidProduct.Data1);
	if (vendor_id != DS_VID
		|| (product_id != DS_PID && product_id != DS_PID_EDGE))
		return DIENUM_CONTINUE;
	if (context->dualsense_index++ != context->target_index)
		return DIENUM_CONTINUE;

	LPDIRECTINPUTDEVICE8 device = NULL;
	if (FAILED(IDirectInput8_CreateDevice(context->dinput,
		&instance->guidInstance, &device, NULL)) || device == NULL)
		return DIENUM_STOP;
	DIPROPGUIDANDPATH property;
	memset(&property, 0, sizeof(property));
	property.diph.dwSize = sizeof(property);
	property.diph.dwHeaderSize = sizeof(property.diph);
	property.diph.dwHow = DIPH_DEVICE;
	if (SUCCEEDED(IDirectInputDevice8_GetProperty(device,
		DIPROP_GUIDANDPATH, &property.diph))) {
		int written = WideCharToMultiByte(CP_UTF8, 0, property.wszPath, -1,
			context->path, sizeof(context->path), NULL, NULL);
		context->found = written > 0;
	}
	IDirectInputDevice8_Release(device);
	return DIENUM_STOP;
}

static int _open_ds_windows(int logical_id) {
	LPDIRECTINPUT8 dinput = NULL;
	if (FAILED(DirectInput8Create(GetModuleHandle(NULL), DIRECTINPUT_VERSION,
		&IID_IDirectInput8, (void **)&dinput, NULL)) || dinput == NULL)
		return -1;
	ds_dinput_enum_context context;
	memset(&context, 0, sizeof(context));
	context.dinput = dinput;
	context.target_index = logical_id;
	IDirectInput8_EnumDevices(dinput, DI8DEVCLASS_GAMECTRL,
		_enum_dinput_dualsense, &context, DIEDFL_ATTACHEDONLY);
	IDirectInput8_Release(dinput);
	if (!context.found) return -1;
	return _open_ds_path(logical_id, context.path);
}
#endif

static int _open_ds_product(int logical_id, unsigned short product_id,
	int product_offset)
{
	struct hid_device_info *devs = hid_enumerate(DS_VID, product_id);
	struct hid_device_info *cur;
	int product_index = 0;
	for (cur = devs; cur; cur = cur->next, product_index++) {
		if (product_offset + product_index != logical_id) continue;
		int slot = _open_ds_path(logical_id, cur->path);
		if (slot >= 0) {
			hid_free_enumeration(devs);
			return slot;
		}
		break;
	}
	hid_free_enumeration(devs);
	return -1;
}

static int _count_ds_product(unsigned short product_id) {
	struct hid_device_info *devs = hid_enumerate(DS_VID, product_id);
	int count = 0;
	for (struct hid_device_info *cur = devs; cur; cur = cur->next) count++;
	hid_free_enumeration(devs);
	return count;
}

static int _open_ds(int did) {
	int s = _find_slot(did);
	if (s >= 0) return s;
	if (!g_ok || did < 0 || did >= DS_MAX_DEV) return -1;

	/* Godot 3.6 assigns Windows DirectInput joypad ids in EnumDevices order.
	   Mirror that order for Sony devices so two identical DualSense pads keep
	   the same player ownership across Godot, HID and WASAPI. XInput devices
	   such as Xbox pads are filtered out before computing this dense index. */
#ifdef _WIN32
	s = _open_ds_windows(did);
	if (s >= 0) return s;
#endif

	/* Other platforms and unusual Windows drivers fall back to hidapi order. */
	int standard_count = _count_ds_product(DS_PID);
	s = _open_ds_product(did, DS_PID, 0);
	if (s >= 0) return s;
	return _open_ds_product(did, DS_PID_EDGE, standard_count);
}

/* ================================================================
 * Instance
 * ================================================================ */
typedef struct { int _unused; } ds5_obj;

static void *ds5_create(godot_object *p, void *d) {
	(void)p; (void)d;
	return CORE->godot_alloc(sizeof(ds5_obj));
}
static void ds5_destroy(godot_object *p, void *d, void *ud) {
	(void)p; (void)d;
	CORE->godot_free(ud);
}

/* ================================================================
 * ds5_set_lightbar(device_id: int, r: float, g: float, b: float) -> bool
 * ================================================================ */
static godot_variant m_set_lb(godot_object *o, void *md, void *ud,
	int n, godot_variant **a)
{
	(void)o; (void)md; (void)ud;
	godot_variant r; CORE->godot_variant_new_bool(&r, false);
	if (n < 4) return r;

	int did  = (int)CORE->godot_variant_as_int(a[0]);
	double rv = CORE->godot_variant_as_real(a[1]);
	double gv = CORE->godot_variant_as_real(a[2]);
	double bv = CORE->godot_variant_as_real(a[3]);

	int s = _open_ds(did);
	if (s < 0) return r;

	ds_led[s][45] = (uint8_t)(rv * 255.0);
	ds_led[s][46] = (uint8_t)(gv * 255.0);
	ds_led[s][47] = (uint8_t)(bv * 255.0);
	_led_send(s);

	CORE->godot_variant_destroy(&r);
	CORE->godot_variant_new_bool(&r, true);
	return r;
}

/* ================================================================
 * Windows audio — waveOut streaming from Godot bus capture
 * ================================================================
 * Godot's AudioEffectCapture provides mixed stereo PCM at mix_rate.
 * We resample to 48kHz (DS5 speaker rate), convert to mono int16,
 * and send to waveOut.
 * ================================================================ */
#if defined(_WIN32)
#define SPK_NUM_BUFFERS      16
#define SPK_MAX_SAMPLES      16384
#define SPK_DEVICE_RATE      48000

static HWAVEOUT  _spk_dev    = NULL;
static int       _spk_open   = 0;
static int       _spk_src_rate = 48000;  /* Godot's mix rate */
static WAVEHDR   _spk_hdr[SPK_NUM_BUFFERS];
static int16_t  *_spk_buf[SPK_NUM_BUFFERS];
static int       _spk_busy[SPK_NUM_BUFFERS];
static uint64_t  _spk_submitted_frames = 0;
static uint64_t  _spk_dropped_writes = 0;
static uint64_t  _spk_prepare_errors = 0;
static uint64_t  _spk_write_errors = 0;
static uint64_t  _spk_played_wrap_base = 0;
static uint32_t  _spk_last_played_raw = 0;
static int       _spk_position_initialized = 0;
static int       _spk_selected_device_index = -1;

static void _spk_close(void) {
	if (_spk_dev != NULL) {
		waveOutReset(_spk_dev);
	}
	for (int i = 0; i < SPK_NUM_BUFFERS; i++) {
		if (_spk_busy[i] && _spk_dev != NULL) {
			waveOutUnprepareHeader(_spk_dev, &_spk_hdr[i], sizeof(WAVEHDR));
		}
		_spk_busy[i] = 0;
		free(_spk_buf[i]);
		_spk_buf[i] = NULL;
	}
	if (_spk_dev != NULL) {
		waveOutClose(_spk_dev);
		_spk_dev = NULL;
	}
	_spk_open = 0;
	_spk_selected_device_index = -1;
}

static int _spk_windows_device_score(const char *name) {
	if (name == NULL) return -1;
	/* "Headset Earphone (Xbox Wireless Controller)" used to satisfy the
	   generic Wireless Controller substring and silently receive all speaker
	   audio when an Xbox pad was enumerated before the DualSense. */
	if (strstr(name, "Xbox") || strstr(name, "XBOX") || strstr(name, "xbox"))
		return -1;
	if (strstr(name, "DualSense") || strstr(name, "DUALSENSE")
		|| strstr(name, "PlayStation") || strstr(name, "PLAYSTATION")
		|| strstr(name, "PS5"))
		return 3;
	if (strstr(name, "Wireless Controller")
		|| strstr(name, "WIRELESS CONTROLLER")
		|| strstr(name, "wireless controller"))
		return 1;
	return -1;
}

/* ---- internal: open waveOut for the DualSense speaker ---- */
static int _spk_find_and_open(void) {
	int ndev = waveOutGetNumDevs();
	WAVEOUTCAPSA caps;
	int selected_device = -1;
	int selected_score = -1;
	int ds_slot = _open_ds(0);
	if (ds_slot >= 0 && ds_path[ds_slot] != NULL)
		selected_device = ds5_haptics_win_find_waveout_device(ds_path[ds_slot]);
	for (int i = 0; i < ndev; i++) {
		if (waveOutGetDevCapsA(i, &caps, sizeof(caps)) != MMSYSERR_NOERROR) continue;
		int score = _spk_windows_device_score(caps.szPname);
		fprintf(stderr, "[DS5-SPEAKER] waveout=%d name=%s score=%d%s\n",
			i, caps.szPname, score, i == selected_device ? " exact" : "");
		if (selected_device < 0 && score > selected_score) {
			selected_device = i;
			selected_score = score;
		}
	}
	if (selected_device < 0) return 0;

	WAVEFORMATEX fmt;
	memset(&fmt, 0, sizeof(fmt));
	fmt.wFormatTag      = WAVE_FORMAT_PCM;
	fmt.nChannels       = 1;
	fmt.nSamplesPerSec  = SPK_DEVICE_RATE;
	fmt.nAvgBytesPerSec = SPK_DEVICE_RATE * 2;
	fmt.nBlockAlign     = 2;
	fmt.wBitsPerSample  = 16;
	fmt.cbSize          = 0;

	if (waveOutOpen(&_spk_dev, selected_device, &fmt, 0, 0,
		CALLBACK_NULL) == MMSYSERR_NOERROR) {
		_spk_selected_device_index = selected_device;
		return 1;
	}
	return 0;
}

/* ---- internal: init speaker (called once) ---- */
static int _spk_init(int src_rate) {
	if (_spk_open) return 1;

	_spk_src_rate = src_rate;
	_spk_submitted_frames = 0;
	_spk_dropped_writes = 0;
	_spk_prepare_errors = 0;
	_spk_write_errors = 0;
	_spk_played_wrap_base = 0;
	_spk_last_played_raw = 0;
	_spk_position_initialized = 0;

	if (!_spk_find_and_open()) return 0;

	for (int i = 0; i < SPK_NUM_BUFFERS; i++) {
		_spk_buf[i] = (int16_t *)calloc(SPK_MAX_SAMPLES, sizeof(int16_t));
		if (_spk_buf[i] == NULL) {
			_spk_close();
			return 0;
		}
		_spk_busy[i] = 0;
	}

	_spk_open = 1;
	return 1;
}

/* ---- internal: recycle finished buffers ---- */
static void _spk_recycle(void) {
	for (int i = 0; i < SPK_NUM_BUFFERS; i++) {
		if (_spk_busy[i] && (_spk_hdr[i].dwFlags & WHDR_DONE)) {
			waveOutUnprepareHeader(_spk_dev, &_spk_hdr[i], sizeof(WAVEHDR));
			_spk_busy[i] = 0;
		}
	}
}

/* ---- internal: write stereo float PCM to waveOut with resampling ----
 * Converts stereo float32 to mono int16, resamples from src_rate to
 * SPK_DEVICE_RATE, and sends to waveOut. */
static int _spk_write(const float *stereo, int frames, float vol) {
	if (!_spk_open || frames < 1) return 0;

	_spk_recycle();

	int h = -1;
	for (int i = 0; i < SPK_NUM_BUFFERS; i++) { if (!_spk_busy[i]) { h = i; break; } }
	if (h < 0) {
		_spk_dropped_writes++;
		return 0;
	}

	/* Resample from src_rate to SPK_DEVICE_RATE */
	double ratio = (double)SPK_DEVICE_RATE / (double)_spk_src_rate;
	int dst_frames = (int)(frames * ratio) + 1;
	if (dst_frames > SPK_MAX_SAMPLES) dst_frames = SPK_MAX_SAMPLES;

	for (int j = 0; j < dst_frames; j++) {
		double src_pos = j / ratio;
		int idx = (int)src_pos;
		double frac = src_pos - (double)idx;

		/* Linear interpolation between two source samples */
		float mono_a = 0.0f, mono_b = 0.0f;
		if (idx < frames) {
			mono_a = (stereo[idx * 2] + stereo[idx * 2 + 1]) * 0.5f * vol;
		}
		if (idx + 1 < frames) {
			mono_b = (stereo[(idx + 1) * 2] + stereo[(idx + 1) * 2 + 1]) * 0.5f * vol;
		} else {
			mono_b = mono_a;
		}

		float mono = mono_a + (mono_b - mono_a) * (float)frac;
		if (mono > 1.0f) mono = 1.0f;
		else if (mono < -1.0f) mono = -1.0f;
		_spk_buf[h][j] = (int16_t)(mono * 32767.0f);
	}

	memset(&_spk_hdr[h], 0, sizeof(WAVEHDR));
	_spk_hdr[h].lpData = (LPSTR)_spk_buf[h];
	_spk_hdr[h].dwBufferLength = dst_frames * 2;
	if (waveOutPrepareHeader(_spk_dev, &_spk_hdr[h], sizeof(WAVEHDR)) != MMSYSERR_NOERROR) {
		_spk_prepare_errors++;
		return 0;
	}
	if (waveOutWrite(_spk_dev, &_spk_hdr[h], sizeof(WAVEHDR)) != MMSYSERR_NOERROR) {
		_spk_write_errors++;
		waveOutUnprepareHeader(_spk_dev, &_spk_hdr[h], sizeof(WAVEHDR));
		return 0;
	}
	_spk_busy[h] = 1;
	_spk_submitted_frames += (uint64_t)dst_frames;
	return 1;
}

/* ---- internal: pump — just recycle finished buffers ---- */
static void _spk_pump(void) {
	if (_spk_open) _spk_recycle();
}

static uint64_t _spk_get_played_frames(void) {
	if (!_spk_open || _spk_dev == NULL) return 0;
	MMTIME position;
	memset(&position, 0, sizeof(position));
	position.wType = TIME_SAMPLES;
	if (waveOutGetPosition(_spk_dev, &position, sizeof(position)) != MMSYSERR_NOERROR)
		return _spk_played_wrap_base + _spk_last_played_raw;
	uint32_t raw = position.u.sample;
	if (_spk_position_initialized && raw < _spk_last_played_raw &&
		_spk_last_played_raw - raw > 0x80000000U)
		_spk_played_wrap_base += (1ULL << 32);
	_spk_position_initialized = 1;
	_spk_last_played_raw = raw;
	return _spk_played_wrap_base + raw;
}

static int _spk_get_busy_buffer_count(void) {
	int count = 0;
	for (int i = 0; i < SPK_NUM_BUFFERS; i++)
		if (_spk_busy[i]) count++;
	return count;
}

/* ---- GDNative: ds5_mixer_open(device_id, sample_rate) -> bool ---- */
static godot_variant m_mx_open(godot_object *o, void *md, void *ud,
	int n, godot_variant **a)
{
	(void)o; (void)md; (void)ud;
	godot_variant r; CORE->godot_variant_new_bool(&r, false);
	if (n < 2) return r;
	int src_rate = (int)CORE->godot_variant_as_int(a[1]);
	if (src_rate < 8000 || src_rate > 96000) src_rate = 48000;
	int ok = _spk_init(src_rate);
	if (ok) {
		/* A directly attached USB DualSense defaults to its headphone path.
		   Pico-based bridges may configure this themselves, but native USB
		   requires the HID audio route before its internal speaker is audible. */
		int did = (int)CORE->godot_variant_as_int(a[0]);
		_speaker_route_enable(did);
	}
	CORE->godot_variant_destroy(&r);
	CORE->godot_variant_new_bool(&r, ok ? true : false);
	return r;
}

/* ---- GDNative: ds5_mixer_write(device_id, stereo_frames, volume) -> bool ----
 * stereo_frames: PoolVector2Array from AudioEffectCapture.get_buffer()
 *                Each Vector2 = (left, right) in range [-1, 1].
 * volume: 0.0–1.0 scalar. */
static godot_variant m_mx_write(godot_object *o, void *md, void *ud,
	int n, godot_variant **a)
{
	(void)o; (void)md; (void)ud;
	godot_variant r; CORE->godot_variant_new_bool(&r, false);
	if (n < 3 || !_spk_open) return r;

	godot_pool_vector2_array pva = CORE->godot_variant_as_pool_vector2_array(a[1]);
	int frames = CORE->godot_pool_vector2_array_size(&pva);
	if (frames < 1) {
		CORE->godot_pool_vector2_array_destroy(&pva);
		return r;
	}

	godot_pool_vector2_array_read_access *ra =
		CORE->godot_pool_vector2_array_read(&pva);
	const godot_vector2 *ptr = CORE->godot_pool_vector2_array_read_access_ptr(ra);
	const float *samples = (const float *)ptr;
	float vol = (float)CORE->godot_variant_as_real(a[2]);

	int ok = _spk_write(samples, frames, vol);

	CORE->godot_pool_vector2_array_read_access_destroy(ra);
	CORE->godot_pool_vector2_array_destroy(&pva);

	CORE->godot_variant_destroy(&r);
	CORE->godot_variant_new_bool(&r, ok ? true : false);
	return r;
}

/* ---- GDNative: ds5_mixer_submit — unused stub ---- */
static godot_variant m_mx_submit(godot_object *o, void *md, void *ud,
	int n, godot_variant **a)
{
	(void)o; (void)md; (void)ud; (void)n; (void)a;
	godot_variant r; CORE->godot_variant_new_bool(&r, false); return r;
}

/* ---- GDNative: ds5_mixer_flush(device_id, delta_sec) -> bool ---- */
static godot_variant m_mx_flush(godot_object *o, void *md, void *ud,
	int n, godot_variant **a)
{
	(void)o; (void)md; (void)ud; (void)n; (void)a;
	godot_variant r; CORE->godot_variant_new_bool(&r, false);
	_spk_pump();
	CORE->godot_variant_destroy(&r);
	CORE->godot_variant_new_bool(&r, _spk_open ? true : false);
	return r;
}

/* ---- GDNative: ds5_mixer_close(device_id) -> bool ---- */
static godot_variant m_mx_close(godot_object *o, void *md, void *ud,
	int n, godot_variant **a)
{
	(void)o; (void)md; (void)ud; (void)n; (void)a;
	godot_variant r; CORE->godot_variant_new_bool(&r, false);
	if (!_spk_open) return r;

	_spk_close();

	CORE->godot_variant_destroy(&r);
	CORE->godot_variant_new_bool(&r, true);
	return r;
}
#elif defined(__APPLE__)
static void _spk_close(void) {
	ds5_haptics_mac_speaker_close();
}

static godot_variant m_mx_open(godot_object *o, void *md, void *ud,
	int n, godot_variant **a)
{
	(void)o; (void)md; (void)ud;
	godot_variant r; CORE->godot_variant_new_bool(&r, false);
	if (n < 2) return r;
	int did = (int)CORE->godot_variant_as_int(a[0]);
	int src_rate = (int)CORE->godot_variant_as_int(a[1]);
	if (src_rate < 8000 || src_rate > 192000) src_rate = 48000;
	_speaker_route_enable(did);
	int ok = ds5_haptics_mac_speaker_open(src_rate);
	CORE->godot_variant_destroy(&r);
	CORE->godot_variant_new_bool(&r, ok ? true : false);
	return r;
}

static godot_variant m_mx_write(godot_object *o, void *md, void *ud,
	int n, godot_variant **a)
{
	(void)o; (void)md; (void)ud;
	godot_variant r; CORE->godot_variant_new_bool(&r, false);
	if (n < 3 || !ds5_haptics_mac_speaker_is_open()) return r;
	godot_pool_vector2_array pva = CORE->godot_variant_as_pool_vector2_array(a[1]);
	int frames = CORE->godot_pool_vector2_array_size(&pva);
	if (frames < 1) {
		CORE->godot_pool_vector2_array_destroy(&pva);
		return r;
	}
	godot_pool_vector2_array_read_access *ra = CORE->godot_pool_vector2_array_read(&pva);
	const float *samples = (const float *)CORE->godot_pool_vector2_array_read_access_ptr(ra);
	float vol = (float)CORE->godot_variant_as_real(a[2]);
	int ok = ds5_haptics_mac_speaker_write(samples, frames, vol);
	CORE->godot_pool_vector2_array_read_access_destroy(ra);
	CORE->godot_pool_vector2_array_destroy(&pva);
	CORE->godot_variant_destroy(&r);
	CORE->godot_variant_new_bool(&r, ok ? true : false);
	return r;
}

static godot_variant m_mx_submit(godot_object *o, void *md, void *ud,
	int n, godot_variant **a)
{
	return m_mx_write(o, md, ud, n, a);
}

static godot_variant m_mx_flush(godot_object *o, void *md, void *ud,
	int n, godot_variant **a)
{
	(void)o; (void)md; (void)ud; (void)n; (void)a;
	godot_variant r; CORE->godot_variant_new_bool(&r, ds5_haptics_mac_speaker_is_open() ? true : false); return r;
}

static godot_variant m_mx_close(godot_object *o, void *md, void *ud,
	int n, godot_variant **a)
{
	(void)o; (void)md; (void)ud; (void)n; (void)a;
	godot_variant r; CORE->godot_variant_new_bool(&r, false);
	if (!ds5_haptics_mac_speaker_is_open()) return r;
	_spk_close();
	CORE->godot_variant_destroy(&r);
	CORE->godot_variant_new_bool(&r, true);
	return r;
}

#elif defined(__linux__)
#define SPK_MAX_SAMPLES      16384
#define SPK_DEVICE_RATE      48000

static snd_pcm_t *_spk_dev = NULL;
static int       _spk_open = 0;
static int       _spk_src_rate = 48000;
static int16_t  *_spk_buf = NULL;
static int       _spk_buf_cap = 0;

static void _spk_close(void) {
	if (_spk_dev != NULL) {
		snd_pcm_drain(_spk_dev);
		snd_pcm_close(_spk_dev);
		_spk_dev = NULL;
	}
	_spk_open = 0;
	free(_spk_buf);
	_spk_buf = NULL;
	_spk_buf_cap = 0;
}

static int _spk_buf_ensure(int needed_frames) {
	if (needed_frames <= _spk_buf_cap) return 1;
	int new_cap = _spk_buf_cap > 0 ? _spk_buf_cap : SPK_MAX_SAMPLES;
	while (new_cap < needed_frames) {
		new_cap *= 2;
	}
	int16_t *new_buf = (int16_t *)realloc(_spk_buf, (size_t)new_cap * sizeof(int16_t));
	if (new_buf == NULL) return 0;
	_spk_buf = new_buf;
	_spk_buf_cap = new_cap;
	return 1;
}

static int _spk_name_matches(const char *text) {
	if (text == NULL) return 0;
	return strcasestr(text, "DualSense") != NULL
		|| strcasestr(text, "Wireless Controller") != NULL
		|| strcasestr(text, "PlayStation") != NULL
		|| strcasestr(text, "PS5") != NULL;
}

static int _spk_try_open_pcm(const char *name) {
	if (name == NULL || name[0] == '\0') return 0;
	if (snd_pcm_open(&_spk_dev, name, SND_PCM_STREAM_PLAYBACK, 0) < 0) {
		_spk_dev = NULL;
		return 0;
	}

	int err = snd_pcm_set_params(
		_spk_dev,
		SND_PCM_FORMAT_S16_LE,
		SND_PCM_ACCESS_RW_INTERLEAVED,
		1,
		SPK_DEVICE_RATE,
		1,
		40000
	);
	if (err < 0) {
		snd_pcm_close(_spk_dev);
		_spk_dev = NULL;
		return 0;
	}

	return 1;
}

static int _spk_find_and_open(void) {
	void **hints = NULL;
	if (snd_device_name_hint(-1, "pcm", &hints) < 0) {
		return 0;
	}

	int opened = 0;
	for (void **cur = hints; cur != NULL && *cur != NULL; cur++) {
		char *name = snd_device_name_get_hint(*cur, "NAME");
		char *desc = snd_device_name_get_hint(*cur, "DESC");
		char *ioid = snd_device_name_get_hint(*cur, "IOID");
		int playback_ok = (ioid == NULL || strcmp(ioid, "Output") == 0);
		int matched = playback_ok && (_spk_name_matches(name) || _spk_name_matches(desc));

		if (matched) {
			if (_spk_try_open_pcm(name)) {
				opened = 1;
				fprintf(stderr, "[DS5] Linux speaker opened: %s\n", desc != NULL ? desc : name);
				free(name);
				free(desc);
				free(ioid);
				break;
			}
		}

		free(name);
		free(desc);
		free(ioid);
	}

	snd_device_name_free_hint(hints);
	return opened;
}

static int _spk_init(int src_rate) {
	if (_spk_open) return 1;
	_spk_src_rate = src_rate;
	if (!_spk_find_and_open()) {
		fprintf(stderr, "[DS5] Linux speaker PCM not found. Controller speaker audio disabled.\n");
		return 0;
	}
	_spk_open = 1;
	return 1;
}

static int _spk_write_pcm(const int16_t *samples, int frames) {
	if (!_spk_open || _spk_dev == NULL || samples == NULL || frames <= 0) return 0;

	const int16_t *ptr = samples;
	int remaining = frames;
	while (remaining > 0) {
		snd_pcm_sframes_t written = snd_pcm_writei(_spk_dev, ptr, remaining);
		if (written == -EPIPE) {
			snd_pcm_prepare(_spk_dev);
			continue;
		}
		if (written == -ESTRPIPE) {
			while ((written = snd_pcm_resume(_spk_dev)) == -EAGAIN) {
				usleep(1000);
			}
			if (written < 0) {
				snd_pcm_prepare(_spk_dev);
			}
			continue;
		}
		if (written < 0) {
			if (snd_pcm_recover(_spk_dev, (int)written, 1) < 0) {
				return 0;
			}
			continue;
		}
		ptr += written;
		remaining -= (int)written;
	}

	return 1;
}

static int _spk_write(const float *stereo, int frames, float vol) {
	if (!_spk_open || frames < 1) return 0;

	double ratio = (double)SPK_DEVICE_RATE / (double)_spk_src_rate;
	int dst_frames = (int)(frames * ratio) + 1;
	if (dst_frames < 1) dst_frames = 1;
	if (!_spk_buf_ensure(dst_frames)) return 0;

	for (int j = 0; j < dst_frames; j++) {
		double src_pos = j / ratio;
		int idx = (int)src_pos;
		double frac = src_pos - (double)idx;

		float mono_a = 0.0f;
		float mono_b = 0.0f;
		if (idx < frames) {
			mono_a = (stereo[idx * 2] + stereo[idx * 2 + 1]) * 0.5f * vol;
		}
		if (idx + 1 < frames) {
			mono_b = (stereo[(idx + 1) * 2] + stereo[(idx + 1) * 2 + 1]) * 0.5f * vol;
		} else {
			mono_b = mono_a;
		}

		float mono = mono_a + (mono_b - mono_a) * (float)frac;
		if (mono > 1.0f) mono = 1.0f;
		else if (mono < -1.0f) mono = -1.0f;
		_spk_buf[j] = (int16_t)(mono * 32767.0f);
	}

	return _spk_write_pcm(_spk_buf, dst_frames);
}

static void _spk_pump(void) {
	if (_spk_open && _spk_dev != NULL) {
		snd_pcm_sframes_t avail = snd_pcm_avail_update(_spk_dev);
		if (avail < 0) {
			snd_pcm_recover(_spk_dev, (int)avail, 1);
		}
	}
}

static godot_variant m_mx_open(godot_object *o, void *md, void *ud,
	int n, godot_variant **a)
{
	(void)o; (void)md; (void)ud;
	godot_variant r; CORE->godot_variant_new_bool(&r, false);
	if (n < 2) return r;
	int did = (int)CORE->godot_variant_as_int(a[0]);
	int src_rate = (int)CORE->godot_variant_as_int(a[1]);
	if (src_rate < 8000 || src_rate > 96000) src_rate = 48000;
	_speaker_route_enable(did);
	int ok = _spk_init(src_rate);
	CORE->godot_variant_destroy(&r);
	CORE->godot_variant_new_bool(&r, ok ? true : false);
	return r;
}

static godot_variant m_mx_write(godot_object *o, void *md, void *ud,
	int n, godot_variant **a)
{
	(void)o; (void)md; (void)ud;
	godot_variant r; CORE->godot_variant_new_bool(&r, false);
	if (n < 3 || !_spk_open) return r;

	godot_pool_vector2_array pva = CORE->godot_variant_as_pool_vector2_array(a[1]);
	int frames = CORE->godot_pool_vector2_array_size(&pva);
	if (frames < 1) {
		CORE->godot_pool_vector2_array_destroy(&pva);
		return r;
	}

	godot_pool_vector2_array_read_access *ra =
		CORE->godot_pool_vector2_array_read(&pva);
	const godot_vector2 *ptr = CORE->godot_pool_vector2_array_read_access_ptr(ra);
	const float *samples = (const float *)ptr;
	float vol = (float)CORE->godot_variant_as_real(a[2]);

	int ok = _spk_write(samples, frames, vol);

	CORE->godot_pool_vector2_array_read_access_destroy(ra);
	CORE->godot_pool_vector2_array_destroy(&pva);

	CORE->godot_variant_destroy(&r);
	CORE->godot_variant_new_bool(&r, ok ? true : false);
	return r;
}

static godot_variant m_mx_submit(godot_object *o, void *md, void *ud,
	int n, godot_variant **a)
{
	(void)o; (void)md; (void)ud; (void)n; (void)a;
	godot_variant r; CORE->godot_variant_new_bool(&r, false); return r;
}

static godot_variant m_mx_flush(godot_object *o, void *md, void *ud,
	int n, godot_variant **a)
{
	(void)o; (void)md; (void)ud; (void)n; (void)a;
	godot_variant r; CORE->godot_variant_new_bool(&r, false);
	_spk_pump();
	CORE->godot_variant_destroy(&r);
	CORE->godot_variant_new_bool(&r, _spk_open ? true : false);
	return r;
}

static godot_variant m_mx_close(godot_object *o, void *md, void *ud,
	int n, godot_variant **a)
{
	(void)o; (void)md; (void)ud; (void)n; (void)a;
	godot_variant r; CORE->godot_variant_new_bool(&r, false);
	if (!_spk_open) return r;

	_spk_close();

	CORE->godot_variant_destroy(&r);
	CORE->godot_variant_new_bool(&r, true);
	return r;
}

#else
/* ---- Stubs for unsupported platforms ---- */
static godot_variant m_mx_open(godot_object *o, void *md, void *ud,
	int n, godot_variant **a)
{
	(void)o; (void)md; (void)ud; (void)n; (void)a;
	godot_variant r; CORE->godot_variant_new_bool(&r, false); return r;
}
static godot_variant m_mx_write(godot_object *o, void *md, void *ud,
	int n, godot_variant **a)
{
	(void)o; (void)md; (void)ud; (void)n; (void)a;
	godot_variant r; CORE->godot_variant_new_bool(&r, false); return r;
}
static godot_variant m_mx_submit(godot_object *o, void *md, void *ud,
	int n, godot_variant **a)
{
	(void)o; (void)md; (void)ud; (void)n; (void)a;
	godot_variant r; CORE->godot_variant_new_bool(&r, false); return r;
}
static godot_variant m_mx_flush(godot_object *o, void *md, void *ud,
	int n, godot_variant **a)
{
	(void)o; (void)md; (void)ud; (void)n; (void)a;
	godot_variant r; CORE->godot_variant_new_bool(&r, false); return r;
}
static godot_variant m_mx_close(godot_object *o, void *md, void *ud,
	int n, godot_variant **a)
{
	(void)o; (void)md; (void)ud; (void)n; (void)a;
	godot_variant r; CORE->godot_variant_new_bool(&r, false); return r;
}
#endif

/* ================================================================
 * Advanced DualSense audio haptics (Windows USB, rear audio pair)
 * ================================================================ */
#if defined(_WIN32) || defined(__APPLE__)
static int audio_haptics_mode_enabled[DS_MAX_DEV] = {0};

static int _set_audio_haptics_mode(int did, int enabled) {
	int slot = _open_ds(did);
	if (slot < 0) return 0;
	if (!enabled && !audio_haptics_mode_enabled[slot]) return 1;
	/* Only touch the two vibration mode bits. The old 0xFC/0xFF masks also
	   marked speaker volume and audio routing as valid while their cached
	   values were zero, muting the controller speaker on first impact.
	   Bit 0 with zero motors lets compatible rumble finish and returns to
	   native audio haptics; bits 0+1 select compatible rumble explicitly. */
	ds_led[slot][1] = enabled ? 0x01 : 0x03;
	ds_led[slot][3] = 0;
	ds_led[slot][4] = 0;
	_led_send(slot);
	ds_led[slot][1] = 0x00;
	audio_haptics_mode_enabled[slot] = enabled ? 1 : 0;
	return 1;
}
#endif

static godot_variant m_haptics_open(godot_object *o, void *md, void *ud,
	int n, godot_variant **a)
{
	(void)o; (void)md; (void)ud;
	int ok = 0;
#ifdef _WIN32
	if (n >= 1) {
		int did = (int)CORE->godot_variant_as_int(a[0]);
		int slot = _open_ds(did);
		if (slot >= 0 && ds_path[slot] != NULL)
			ok = ds5_haptics_win_open(did, ds_path[slot]);
	}
#elif defined(__APPLE__)
	if (n >= 1) {
		int did = (int)CORE->godot_variant_as_int(a[0]);
		ok = ds5_haptics_mac_open(did);
	}
#endif
	godot_variant r;
	CORE->godot_variant_new_bool(&r, ok ? true : false);
	return r;
}

static godot_variant m_haptics_available(godot_object *o, void *md, void *ud,
	int n, godot_variant **a)
{
	(void)o; (void)md; (void)ud;
	int ok = 0;
#ifdef _WIN32
	if (n >= 1)
		ok = ds5_haptics_win_is_available((int)CORE->godot_variant_as_int(a[0]));
#elif defined(__APPLE__)
	if (n >= 1)
		ok = ds5_haptics_mac_is_available((int)CORE->godot_variant_as_int(a[0]));
#endif
	godot_variant r;
	CORE->godot_variant_new_bool(&r, ok ? true : false);
	return r;
}

static godot_variant m_haptics_play(godot_object *o, void *md, void *ud,
	int n, godot_variant **a)
{
	(void)o; (void)md; (void)ud;
	godot_variant r;
	CORE->godot_variant_new_bool(&r, false);
#if defined(_WIN32) || defined(__APPLE__)
	if (n < 7) return r;
	int did = (int)CORE->godot_variant_as_int(a[0]);
#ifdef _WIN32
	if (!ds5_haptics_win_is_available(did)) return r;
#else
	if (!ds5_haptics_mac_is_available(did)) return r;
#endif
	godot_pool_vector2_array amplitude =
		CORE->godot_variant_as_pool_vector2_array(a[1]);
	godot_pool_vector2_array frequency =
		CORE->godot_variant_as_pool_vector2_array(a[2]);
	int amplitude_count = CORE->godot_pool_vector2_array_size(&amplitude);
	int frequency_count = CORE->godot_pool_vector2_array_size(&frequency);
	if (amplitude_count < 2) {
		CORE->godot_pool_vector2_array_destroy(&amplitude);
		CORE->godot_pool_vector2_array_destroy(&frequency);
		return r;
	}
	godot_pool_vector2_array_read_access *amplitude_access =
		CORE->godot_pool_vector2_array_read(&amplitude);
	godot_pool_vector2_array_read_access *frequency_access =
		frequency_count > 0 ? CORE->godot_pool_vector2_array_read(&frequency) : NULL;
	const float *amplitude_points = (const float *)
		CORE->godot_pool_vector2_array_read_access_ptr(amplitude_access);
	const float *frequency_points = frequency_access != NULL ? (const float *)
		CORE->godot_pool_vector2_array_read_access_ptr(frequency_access) : NULL;
	float intensity = (float)CORE->godot_variant_as_real(a[3]);
	float left_gain = (float)CORE->godot_variant_as_real(a[4]);
	float right_gain = (float)CORE->godot_variant_as_real(a[5]);
	float pitch_scale = (float)CORE->godot_variant_as_real(a[6]);
	/* Switch only the target controller after its audio
	   endpoint is ready. Other local DualSense controllers remain independent. */
	int ok = _set_audio_haptics_mode(did, 1);
	if (ok) {
#ifdef _WIN32
		ok = ds5_haptics_win_play(did, amplitude_points, amplitude_count,
			frequency_points, frequency_count, intensity, left_gain, right_gain,
			pitch_scale);
#else
		ok = ds5_haptics_mac_play(did, amplitude_points, amplitude_count,
			frequency_points, frequency_count, intensity, left_gain, right_gain,
			pitch_scale);
#endif
	}
	if (!ok) _set_audio_haptics_mode(did, 0);
	CORE->godot_pool_vector2_array_read_access_destroy(amplitude_access);
	if (frequency_access != NULL)
		CORE->godot_pool_vector2_array_read_access_destroy(frequency_access);
	CORE->godot_pool_vector2_array_destroy(&amplitude);
	CORE->godot_pool_vector2_array_destroy(&frequency);
	CORE->godot_variant_destroy(&r);
	CORE->godot_variant_new_bool(&r, ok ? true : false);
#endif
	return r;
}

static godot_variant m_haptics_stop(godot_object *o, void *md, void *ud,
	int n, godot_variant **a)
{
	(void)o; (void)md; (void)ud;
#ifdef _WIN32
	int did = n >= 1 ? (int)CORE->godot_variant_as_int(a[0]) : -1;
	ds5_haptics_win_stop(did);
#elif defined(__APPLE__)
	int did = n >= 1 ? (int)CORE->godot_variant_as_int(a[0]) : -1;
	ds5_haptics_mac_stop(did);
#endif
	godot_variant r;
	CORE->godot_variant_new_bool(&r, true);
	return r;
}

static godot_variant m_haptics_close(godot_object *o, void *md, void *ud,
	int n, godot_variant **a)
{
	(void)o; (void)md; (void)ud;
#if defined(_WIN32) || defined(__APPLE__)
	int did = n >= 1 ? (int)CORE->godot_variant_as_int(a[0]) : -1;
	for (int slot = 0; slot < DS_MAX_DEV; slot++) {
		if (ds_id[slot] >= 0 && (did < 0 || ds_id[slot] == did))
			_set_audio_haptics_mode(ds_id[slot], 0);
	}
#ifdef _WIN32
	ds5_haptics_win_close(did);
#else
	ds5_haptics_mac_close(did);
#endif
#endif
	godot_variant r;
	CORE->godot_variant_new_bool(&r, true);
	return r;
}

/* Windows diagnostic counters. Stat ids:
 * 0 submitted frames, 1 played frames, 2 queued frames, 3 busy buffers,
 * 4 dropped writes, 5 prepare errors, 6 write errors,
 * 7 selected waveOut device index. Other platforms return 0. */
static godot_variant m_mx_get_stat(godot_object *o, void *md, void *ud,
	int n, godot_variant **a)
{
	(void)o; (void)md; (void)ud;
	int64_t value = 0;
	if (n >= 1) {
		int stat_id = (int)CORE->godot_variant_as_int(a[0]);
#ifdef _WIN32
		uint64_t played = 0;
		switch (stat_id) {
			case 0: value = (int64_t)_spk_submitted_frames; break;
			case 1: value = (int64_t)_spk_get_played_frames(); break;
			case 2:
				played = _spk_get_played_frames();
				value = (int64_t)(_spk_submitted_frames > played ? _spk_submitted_frames - played : 0);
				break;
			case 3: value = (int64_t)_spk_get_busy_buffer_count(); break;
			case 4: value = (int64_t)_spk_dropped_writes; break;
			case 5: value = (int64_t)_spk_prepare_errors; break;
			case 6: value = (int64_t)_spk_write_errors; break;
			case 7: value = (int64_t)_spk_selected_device_index; break;
			default: break;
		}
#else
		(void)stat_id;
#endif
	}
	godot_variant r;
	CORE->godot_variant_new_int(&r, value);
	return r;
}

/* ================================================================
 * ds5_is_connected(device_id) -> bool
 * ================================================================ */
static godot_variant m_is_conn(godot_object *o, void *md, void *ud,
	int n, godot_variant **a)
{
	(void)o; (void)md; (void)ud;
	godot_variant r; CORE->godot_variant_new_bool(&r, false);
	if (n < 1) return r;

	if (_open_ds((int)CORE->godot_variant_as_int(a[0])) >= 0) {
		CORE->godot_variant_destroy(&r);
		CORE->godot_variant_new_bool(&r, true);
	}
	return r;
}

/* ================================================================
 * GDNative Lifecycle
 * ================================================================ */
void GDN_EXPORT godot_gdnative_init(godot_gdnative_init_options *opts) {
	GDNATIVE_API_INIT(opts);
	memset(ds_h, 0, sizeof(ds_h));
	memset(ds_path, 0, sizeof(ds_path));
	for (int i = 0; i < DS_MAX_DEV; i++) {
		ds_id[i] = -1;
#if defined(_WIN32) || defined(__APPLE__)
		audio_haptics_mode_enabled[i] = 0;
#endif
	}
	g_ok = (hid_init() == 0);
}

void GDN_EXPORT godot_gdnative_terminate(godot_gdnative_terminate_options *opts) {
	(void)opts;

#if defined(_WIN32) || defined(__APPLE__)
	for (int slot = 0; slot < DS_MAX_DEV; slot++)
		if (ds_id[slot] >= 0) _set_audio_haptics_mode(ds_id[slot], 0);
#ifdef _WIN32
	ds5_haptics_win_close(-1);
#else
	ds5_haptics_mac_close(-1);
#endif
	_spk_close();
#elif defined(__linux__)
	_spk_close();
#endif

	for (int i = 0; i < DS_MAX_DEV; i++) {
		if (ds_h[i]) { hid_close(ds_h[i]); ds_h[i] = NULL; }
		free(ds_path[i]);
		ds_path[i] = NULL;
	}
	if (g_ok) { hid_exit(); g_ok = 0; }
}

void GDN_EXPORT godot_nativescript_init(void *handle) {
	godot_instance_create_func  cr  = { ds5_create, NULL, NULL };
	godot_instance_destroy_func de  = { ds5_destroy, NULL, NULL };
	godot_instance_method       m   = { NULL, NULL, NULL };
	godot_method_attributes     attr = { GODOT_METHOD_RPC_MODE_DISABLED };

	NS->godot_nativescript_register_class(handle, "DS5Native", "Reference", cr, de);

	m.method = m_set_lb;
	NS->godot_nativescript_register_method(handle, "DS5Native", "ds5_set_lightbar", attr, m);
	m.method = m_mx_open;
	NS->godot_nativescript_register_method(handle, "DS5Native", "ds5_mixer_open", attr, m);
	m.method = m_mx_write;
	NS->godot_nativescript_register_method(handle, "DS5Native", "ds5_mixer_write", attr, m);
	m.method = m_mx_submit;
	NS->godot_nativescript_register_method(handle, "DS5Native", "ds5_mixer_submit", attr, m);
	m.method = m_mx_flush;
	NS->godot_nativescript_register_method(handle, "DS5Native", "ds5_mixer_flush", attr, m);
	m.method = m_mx_close;
	NS->godot_nativescript_register_method(handle, "DS5Native", "ds5_mixer_close", attr, m);
	m.method = m_mx_get_stat;
	NS->godot_nativescript_register_method(handle, "DS5Native", "ds5_mixer_get_stat", attr, m);
	m.method = m_haptics_open;
	NS->godot_nativescript_register_method(handle, "DS5Native", "ds5_haptics_open", attr, m);
	m.method = m_haptics_available;
	NS->godot_nativescript_register_method(handle, "DS5Native", "ds5_haptics_is_available", attr, m);
	m.method = m_haptics_play;
	NS->godot_nativescript_register_method(handle, "DS5Native", "ds5_haptics_play", attr, m);
	m.method = m_haptics_stop;
	NS->godot_nativescript_register_method(handle, "DS5Native", "ds5_haptics_stop", attr, m);
	m.method = m_haptics_close;
	NS->godot_nativescript_register_method(handle, "DS5Native", "ds5_haptics_close", attr, m);
	m.method = m_is_conn;
	NS->godot_nativescript_register_method(handle, "DS5Native", "ds5_is_connected", attr, m);
}

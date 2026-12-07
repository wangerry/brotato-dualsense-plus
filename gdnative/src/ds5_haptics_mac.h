#ifndef DS5_HAPTICS_MAC_H
#define DS5_HAPTICS_MAC_H

#ifdef __cplusplus
extern "C" {
#endif

int ds5_haptics_mac_open(int device_id);
int ds5_haptics_mac_is_available(int device_id);
int ds5_haptics_mac_play(int device_id,
	const float *amplitude_points, int amplitude_count,
	const float *frequency_points, int frequency_count, float intensity,
	float left_gain, float right_gain, float pitch_scale);
void ds5_haptics_mac_stop(int device_id);
void ds5_haptics_mac_close(int device_id);

int ds5_haptics_mac_speaker_open(int src_rate);
int ds5_haptics_mac_speaker_write(const float *stereo, int frames, float vol);
int ds5_haptics_mac_speaker_is_open(void);
void ds5_haptics_mac_speaker_close(void);

#ifdef __cplusplus
}
#endif

#endif

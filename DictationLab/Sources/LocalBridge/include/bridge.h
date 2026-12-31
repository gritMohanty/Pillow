#pragma once
#ifdef __cplusplus
extern "C" {
#endif
void * turbo_open(const char *path);
void turbo_close(void *handle);
const char * turbo_read(void *handle, const float *samples, int n, const char *prompt, const char *lang);
typedef struct { double cpu, memory, swap, free_memory; } LabReading;
LabReading lab_read(void);
#ifdef __cplusplus
}
#endif

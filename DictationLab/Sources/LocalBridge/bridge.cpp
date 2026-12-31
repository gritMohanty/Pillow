#include "bridge.h"
#include <whisper.h>
#include <string>
#include <mach/mach.h>
#include <sys/resource.h>
#include <sys/sysctl.h>

struct Turbo {
    whisper_context *ctx;
    std::string text;
};
static void quiet(ggml_log_level,const char*,void*) {}
void *turbo_open(const char *path) {
    whisper_log_set(quiet,nullptr);
    auto cfg = whisper_context_default_params();
    cfg.use_gpu = true;
    auto *ctx = whisper_init_from_file_with_params(path,cfg);
    if (!ctx) return nullptr;
    if (whisper_model_n_audio_layer(ctx)!=32 || whisper_model_n_text_layer(ctx)!=4 ||
        whisper_model_n_mels(ctx)!=128 || !whisper_is_multilingual(ctx)){
        whisper_free(ctx); return nullptr;
    }
    return new Turbo{ctx,{}};
}
void turbo_close(void *handle) {
    auto *m = static_cast<Turbo*>(handle);
    whisper_free(m->ctx);
    delete m;
}
const char *turbo_read(void *handle,const float *samples,int n,const char *prompt,const char *lang){
    auto *m = static_cast<Turbo*>(handle);
    auto p = whisper_full_default_params(WHISPER_SAMPLING_GREEDY);
    p.print_realtime=p.print_progress=p.print_timestamps=p.print_special=false;
    p.n_threads=4; p.no_context=true; p.translate=false; p.language=lang;
    p.initial_prompt=*prompt ? prompt : nullptr;
    p.temperature_inc=0;
    if (whisper_full(m->ctx,p,samples,n)!=0) return nullptr;
    m->text.clear();
    for(int i=0;i<whisper_full_n_segments(m->ctx);++i)
        m->text += whisper_full_get_segment_text(m->ctx,i);
    return m->text.c_str();
}
LabReading lab_read() {
    rusage u{}; getrusage(RUSAGE_SELF,&u);
    double cpu = u.ru_utime.tv_sec + u.ru_stime.tv_sec + (u.ru_utime.tv_usec+u.ru_stime.tv_usec)*1e-6;
    task_vm_info_data_t vm{}; mach_msg_type_number_t count=TASK_VM_INFO_COUNT;
    double mem = task_info(mach_task_self(),TASK_VM_INFO,(task_info_t)&vm,&count)==KERN_SUCCESS ? vm.phys_footprint/1048576. : -1;
    xsw_usage swap{}; size_t len=sizeof(swap);
    double used = sysctlbyname("vm.swapusage",&swap,&len,nullptr,0)==0 ? swap.xsu_used/1048576. : -1;
    return {cpu,mem,used,-1};
}

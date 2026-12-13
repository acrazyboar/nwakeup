#include "c-api.h"
static inline const SherpaOnnxOfflineRecognizer *loadModel(const char *model, const char *tokens) {
    SherpaOnnxOfflineRecognizerConfig cfg = {0};
    cfg.feat_config.sample_rate = 16000;
    cfg.feat_config.feature_dim = 80;
    cfg.model_config.sense_voice.model = model;
    cfg.model_config.sense_voice.language = "zh";
    cfg.model_config.tokens = tokens;
    cfg.model_config.num_threads = 3;
    cfg.model_config.provider = "cpu";
    cfg.decoding_method = "greedy_search";
    return SherpaOnnxCreateOfflineRecognizer(&cfg);
}

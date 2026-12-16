#ifndef OGS_SCORE_ESTIMATOR_H
#define OGS_SCORE_ESTIMATOR_H

#ifdef __cplusplus
extern "C" {
#endif

int estimate(int width, int height, int *data, int player_to_move, int trials, float tolerance);

#ifdef __cplusplus
}
#endif

#endif

/*
 * control_task.h
 *
 *  Authors: 	Roel Smeets & Gerard Harkema
 *  Revision: V2.0
 *  Modified: 01-12-2026 (prototypes taken from ControlTask.c)
 */ 


#ifndef CONTROLTASK_H_
#define CONTROLTASK_H_

#include <stdint.h>

///////////////////////////////////////////////////////////////////////////////
// function prototypes

void ClockInterruptHandler(void);
bool StartClockTimer(uint32_t intervalUs);
void PositionControlTask(void *pvParameters);
void ParameterControlTask(void *pvParameters);

#endif /* CONTROLTASK_H_ */

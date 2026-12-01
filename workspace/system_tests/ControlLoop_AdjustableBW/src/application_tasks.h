/*
 * application_tasks.h
 *
 * Created: 27-11-2023 15:01:19
 *  Authors: 	Roel Smeets & Gerard Harkema
 *  Revision: V2.0
 *  Modified: 01-12-2026 (ported from ApplicationTasks.h)
 */ 


#ifndef APPLICATIONTASKS_H_
#define APPLICATIONTASKS_H_

#include "freertos/FreeRTOS.h"
#include "freertos/event_groups.h"
#include "freertos/queue.h"
#include "freertos/semphr.h"
#include "hardware_config.h"

///////////////////////////////////////////////////////////////////////////////
// objects made available for external use

extern EventGroupHandle_t	handle_ThreadEventGroup;
extern SemaphoreHandle_t	handle_RestartSemaphore;
extern QueueHandle_t		handle_ParameterQueue;
extern HardwareConfig		*hardwareConfig;

///////////////////////////////////////////////////////////////////////////////
// bool IsInputBitSet(uint8_t bitNumber)
//
// replaces port_IsBitSet() of the old library; reads the bit via GetInput()

static inline bool IsInputBitSet(uint8_t bitNumber)
{
	return ((hardwareConfig->dio.GetInput() & (1 << bitNumber)) != 0);
}

///////////////////////////////////////////////////////////////////////////////
// function prototypes

void StartApplicationTasks(void);


#endif /* APPLICATIONTASKS_H_ */

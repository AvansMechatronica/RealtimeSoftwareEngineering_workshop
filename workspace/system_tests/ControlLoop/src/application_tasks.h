/*
 * application_tasks.h
 *
 * Created: 10-9-2023 09:48:15
 *  Authors: 	Roel Smeets & Gerard Harkema
 *  Revision: V2.0
 *  Modified: 01-12-2026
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

extern HardwareConfig *hardwareConfig;

///////////////////////////////////////////////////////////////////////////////
// function prototypes

void StartApplicationTasks(void);
void ApplicationTask(void *pvParameters);

#endif /* APPLICATIONTASKS_H_ */

/*
 * button_handler_task.h
 *
 * Created: 23-11-2023 13:17:49
 *  Author: rasmsmee
 *  Revision: V2.0
 *  Modified: 01-12-2026 (ported from ButtonHandlerTask.h)
 */ 


#ifndef BUTTONHANDLERTASK_H_
#define BUTTONHANDLERTASK_H_

#include "freertos/FreeRTOS.h"
#include "freertos/semphr.h"

///////////////////////////////////////////////////////////////////////////////
// objects made available for external use

extern SemaphoreHandle_t handle_RestartSemaphore;


///////////////////////////////////////////////////////////////////////////////
// function prototypes

void ButtonHandlerTask(void *pvParameters);


#endif /* BUTTONHANDLERTASK_H_ */
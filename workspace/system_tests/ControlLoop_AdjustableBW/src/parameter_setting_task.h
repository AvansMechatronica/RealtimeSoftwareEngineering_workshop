/*
 * parameter_setting_task.h
 *
 * Created: 23-11-2023 13:20:37
 *  Author: rasmsmee
 *  Revision: V2.0
 *  Modified: 01-12-2026 (ported from ParameterSettingTask.h)
 */ 


#ifndef PARAMETERSETTINGTASK_H_
#define PARAMETERSETTINGTASK_H_

//////////////////////////////////////////////////////////////////////////////
// #define's

// Bandwidth limits

#define WBMFACTOR_MIN	0.012
#define WBMFACTOR_MAX	0.037

#define WBMTHRESHOLD	0.001

//////////////////////////////////////////////////////////////////////////////
// function prototypes

void ParameterSettingTask(void *pvParameters);


#endif /* PARAMETERSETTINGTASK_H_ */
/*
 * position_controller.h
 *
 * Created: 18-9-2023 10:52:38
 *  Author: rasmsmee
 *  Revision: V2.0
 *  Modified: 01-12-2026 (ported from PositionController.h)
 */ 


#ifndef POSITIONCONTROLLER_H_
#define POSITIONCONTROLLER_H_

///////////////////////////////////////////////////////////////////////////////
// function prototypes

void posctrl_InitParameters(double wbmFactor);
void posctrl_RunController_MotorSide(void);

#endif /* POSITIONCONTROLLER_H_ */
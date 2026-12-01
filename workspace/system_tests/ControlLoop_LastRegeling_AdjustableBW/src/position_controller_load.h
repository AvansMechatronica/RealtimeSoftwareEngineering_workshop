/*
 * PositionController.h
 *
 * Created: 18-9-2023 10:52:38
 *  Author: rasmsmee
 *  Revision: V2.0
 *  Modified: 01-12-2026 (ported from PositionControllerLoad.h)
 */ 


#ifndef POSITIONCONTROLLER_H_
#define POSITIONCONTROLLER_H_

void posctrlLoad_InitParameters(double wblFactor);
void posctrlLoad_RunController(void);

#endif /* POSITIONCONTROLLER_H_ */
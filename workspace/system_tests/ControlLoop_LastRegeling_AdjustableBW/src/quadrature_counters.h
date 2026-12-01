/*
 * quadrature_counters.h
 *
 * Created: 23-11-2023 11:56:06
 *  Author: rasmsmee
 *  Revision: V2.0
 *  Modified: 01-12-2026 (ported from QuadratureCounters.h)
 */ 


#ifndef QUADRATURECOUNTERS_H_
#define QUADRATURECOUNTERS_H_

///////////////////////////////////////////////////////////////////////////////
// function prototypes

void QCEncodersSetup(void);
void QCEncodersShowCount(const char *idString);
void QCEncodersClearCount(void);

#endif /* QUADRATURECOUNTERS_H_ */
///////////////////////////////////////////////////////////////////////////////
//
// nodemcu_params.c - tabel met live instelbare parameters
//
// Revision: V0.1
// Modified: 11-12-2026
//
///////////////////////////////////////////////////////////////////////////////

#include <string.h>

#include "nodemcu_params.h"

typedef struct
{
    char           name[NODEMCU_PARAM_NAME_LEN];
    volatile float value;
    float          min;
    float          max;
} nodemcu_param_t;

static nodemcu_param_t params[NODEMCU_MAX_PARAMS];
static volatile int    nParams = 0;

static float clamp(double v, float lo, float hi)
{
    if (v < lo) return lo;
    if (v > hi) return hi;
    return (float)v;
}

static int find(const char *name)
{
    int i;
    for (i = 0; i < nParams; i++)
    {
        if (strncmp(params[i].name, name, NODEMCU_PARAM_NAME_LEN) == 0)
        {
            return i;
        }
    }
    return -1;
}

int nodemcu_param_register(const char *name, double init, double min, double max)
{
    int i = find(name);
    if (i < 0)
    {
        if (nParams >= NODEMCU_MAX_PARAMS)
        {
            return -1;
        }
        i = nParams;
        strncpy(params[i].name, name, NODEMCU_PARAM_NAME_LEN - 1);
        params[i].name[NODEMCU_PARAM_NAME_LEN - 1] = '\0';
        nParams = i + 1;
    }
    params[i].min = (float)min;
    params[i].max = (float)max;
    params[i].value = clamp(init, params[i].min, params[i].max);
    return i;
}

double nodemcu_param_get(int index)
{
    if (index < 0 || index >= nParams)
    {
        return 0.0;
    }
    return (double)params[index].value;
}

int nodemcu_param_set(const char *name, double value, double *applied)
{
    int i = find(name);
    if (i < 0)
    {
        return -1;
    }
    params[i].value = clamp(value, params[i].min, params[i].max);
    if (applied != 0)
    {
        *applied = (double)params[i].value;
    }
    return 0;
}

int nodemcu_param_count(void)
{
    return nParams;
}

const char *nodemcu_param_name(int index)
{
    return (index >= 0 && index < nParams) ? params[index].name : "";
}

double nodemcu_param_min(int index)
{
    return (index >= 0 && index < nParams) ? params[index].min : 0.0;
}

double nodemcu_param_max(int index)
{
    return (index >= 0 && index < nParams) ? params[index].max : 0.0;
}

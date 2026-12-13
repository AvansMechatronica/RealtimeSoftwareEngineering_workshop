///////////////////////////////////////////////////////////////////////////////
//
// scicos_std_blocks.c
//
// Eigen implementaties van veelgebruikte standaard Xcos-blokken, voor op de
// ESP32 (de Scilab-bibliotheek libsciscicos_blocks is daar niet beschikbaar).
// Ze zijn op de pc getest tegen de originele Scilab-functies (zie
// target/host_test/), met dezelfde parameterindeling.
//
// Ondersteund (blok in Xcos -> computational function):
//   CONST_m                   -> cstblk4_m
//   CONST                     -> cstblk4
//   BIGSOM_f                  -> sum        (type 2)
//   SUMMATION (double)        -> summation
//   GAINBLK (double)          -> gainblk
//   DLR, DLSS                 -> dsslti4
//   SATURATION (zonder zero-crossing) -> satur
//   MUX, DEMUX                -> multiplex
//   Counter                   -> counter
//
// Gebruik je een ander blok, dan geeft de linker "undefined reference to
// <naam>". Voeg dan hier een implementatie toe (en test hem op de pc).
//
// Revision: V0.2
// Modified: 11-12-2026
//
///////////////////////////////////////////////////////////////////////////////

#include <string.h>
#include "scicos_block4.h"

// Voor de pc-test kunnen de namen een voorvoegsel krijgen, zodat ze naast
// de originele Scilab-functies gelinkt kunnen worden.
#ifdef NM_STD_TEST
#define NM_STD(name) nm_##name
#else
#define NM_STD(name) name
#endif

extern void *scicos_malloc(size_t size);
extern void  scicos_free(void *p);

static int in_rows(scicos_block *b, int i)  { return b->insz[i]; }
static int in_cols(scicos_block *b, int i)  { return b->insz[b->nin + i]; }
static int out_rows(scicos_block *b, int i) { return b->outsz[i]; }
static int out_cols(scicos_block *b, int i) { return b->outsz[b->nout + i]; }

///////////////////////////////////////////////////////////////////////////////
// constante: y = opar(1)

void NM_STD(cstblk4_m)(scicos_block *block, int flag)
{
    (void)flag;
    int n = out_rows(block, 0) * out_cols(block, 0);
    memcpy(block->outptr[0], block->oparptr[0], (size_t)n * sizeof(double));
}

///////////////////////////////////////////////////////////////////////////////
// CONST: y = rpar

void NM_STD(cstblk4)(scicos_block *block, int flag)
{
    (void)flag;
    memcpy(block->outptr[0], block->rpar, (size_t)block->nrpar * sizeof(double));
}

///////////////////////////////////////////////////////////////////////////////
// BIGSOM_f (type 2): y[i] = som_k rpar[k] * u_k[i]  (i over de uitgangsgrootte)

void NM_STD(sum)(int *flag, int *nclock, double *t, double xd[], double x[], int *nx,
                 double z[], int *nz, double tvec[], int *ntvec, double rpar[], int *nrpar,
                 int ipar[], int *nipar, double *inptr[], int insz[], int *nin,
                 double *outptr[], int outsz[], int *nout)
{
    (void)flag; (void)nclock; (void)t; (void)xd; (void)x; (void)nx; (void)z; (void)nz;
    (void)tvec; (void)ntvec; (void)nrpar; (void)ipar; (void)nipar; (void)nout;
    double *y = outptr[0];
    int n = outsz[0];
    int i, k;

    (void)insz;
    for (i = 0; i < n; i++)
    {
        double s = 0.0;
        for (k = 0; k < *nin; k++)
        {
            s += rpar[k] * inptr[k][i];
        }
        y[i] = s;
    }
}

///////////////////////////////////////////////////////////////////////////////
// SUMMATION (double): y = som_k ipar[k] * u_k ; met één ingang: y = som_i u[i]
// (bij één ingang wordt het teken genegeerd, net als in Scilab)

void NM_STD(summation)(scicos_block *block, int flag)
{
    double *y = (double *)block->outptr[0];
    int n = out_rows(block, 0) * out_cols(block, 0);
    int i, k;

    if (flag != 1 && flag != 6)
    {
        return;
    }
    if (block->nin == 1)
    {
        double *u = (double *)block->inptr[0];
        int nu = in_rows(block, 0) * in_cols(block, 0);
        double s = 0.0;
        for (i = 0; i < nu; i++)
        {
            s += u[i];
        }
        y[0] = s;
    }
    else
    {
        for (i = 0; i < n; i++)
        {
            double s = 0.0;
            for (k = 0; k < block->nin; k++)
            {
                s += block->ipar[k] * ((double *)block->inptr[k])[i];
            }
            y[i] = s;
        }
    }
}

///////////////////////////////////////////////////////////////////////////////
// GAINBLK (double): scalair -> elementgewijs, anders y = G * u

void NM_STD(gainblk)(scicos_block *block, int flag)
{
    double *u = (double *)block->inptr[0];
    double *y = (double *)block->outptr[0];
    double *G = block->rpar;
    int nu = in_rows(block, 0), mu = in_cols(block, 0);
    int ny = out_rows(block, 0);
    int i, j, k;

    (void)flag;
    if (block->nrpar == 1)
    {
        for (i = 0; i < nu * mu; i++)
        {
            y[i] = G[0] * u[i];
        }
    }
    else
    {
        for (j = 0; j < mu; j++)
        {
            for (i = 0; i < ny; i++)
            {
                double s = 0.0;
                for (k = 0; k < nu; k++)
                {
                    s += G[i + k * ny] * u[k + j * nu];
                }
                y[i + j * ny] = s;
            }
        }
    }
}

///////////////////////////////////////////////////////////////////////////////
// DLR / DLSS: discreet toestandsmodel
//   rpar = [A(:); B(:); C(:); D(:)], toestand z (nz)
//   flag 1/6: y = C z + D u      flag 2: z = A z + B u

void NM_STD(dsslti4)(scicos_block *block, int flag)
{
    double *u = (double *)block->inptr[0];
    double *y = (double *)block->outptr[0];
    double *z = block->z;
    double *rpar = block->rpar;
    int nz = block->nz;
    int nu = in_rows(block, 0);
    int ny = out_rows(block, 0);
    double *A = rpar;
    double *B = A + nz * nz;
    double *C = B + nz * nu;
    double *D = C + ny * nz;
    int i, k;

    if (flag == 1 || flag == 6)
    {
        int hasD = (block->nrpar > nz * nz + nz * nu + ny * nz);
        for (i = 0; i < ny; i++)
        {
            double s = 0.0;
            for (k = 0; k < nz; k++)
            {
                s += C[i + k * ny] * z[k];
            }
            if (hasD)
            {
                for (k = 0; k < nu; k++)
                {
                    s += D[i + k * ny] * u[k];
                }
            }
            y[i] = s;
        }
    }
    else if (flag == 2 && nz > 0)
    {
        double *w = (double *)*block->work;
        memcpy(w, z, (size_t)nz * sizeof(double));
        for (i = 0; i < nz; i++)
        {
            double s = 0.0;
            for (k = 0; k < nz; k++)
            {
                s += A[i + k * nz] * w[k];
            }
            for (k = 0; k < nu; k++)
            {
                s += B[i + k * nz] * u[k];
            }
            z[i] = s;
        }
    }
    else if (flag == 4)
    {
        *block->work = scicos_malloc(sizeof(double) * (size_t)(nz > 0 ? nz : 1));
    }
    else if (flag == 5)
    {
        if (*block->work != NULL)
        {
            scicos_free(*block->work);
            *block->work = NULL;
        }
    }
}

///////////////////////////////////////////////////////////////////////////////
// SATURATION: y = min(max(u, rpar[1]), rpar[0])

void NM_STD(satur)(scicos_block *block, int flag)
{
    double *u = (double *)block->inptr[0];
    double *y = (double *)block->outptr[0];
    double maxv = block->rpar[0];
    double minv = block->rpar[1];

    if (flag == 1 || flag == 6)
    {
        if (u[0] >= maxv)
        {
            y[0] = maxv;
        }
        else if (u[0] <= minv)
        {
            y[0] = minv;
        }
        else
        {
            y[0] = u[0];
        }
    }
}

///////////////////////////////////////////////////////////////////////////////
// MUX / DEMUX

void NM_STD(multiplex)(scicos_block *block, int flag)
{
    int i, offset = 0;

    (void)flag;
    if (block->nin == 1)
    {
        double *u = (double *)block->inptr[0];
        for (i = 0; i < block->nout; i++)
        {
            int n = out_rows(block, i) * out_cols(block, i);
            memcpy(block->outptr[i], u + offset, (size_t)n * sizeof(double));
            offset += n;
        }
    }
    else
    {
        double *y = (double *)block->outptr[0];
        for (i = 0; i < block->nin; i++)
        {
            int n = in_rows(block, i) * in_cols(block, i);
            memcpy(y + offset, block->inptr[i], (size_t)n * sizeof(double));
            offset += n;
        }
    }
}

///////////////////////////////////////////////////////////////////////////////
// Counter: ipar = [regel; max; min], toestand z[0]

void NM_STD(counter)(scicos_block *block, int flag)
{
    double *y = (double *)block->outptr[0];
    double *z = block->z;
    int *ipar = block->ipar;

    if (flag == 1)
    {
        if (ipar[0] == 1)
        {
            y[0] = z[0] + ipar[2];
        }
        else
        {
            y[0] = ipar[1] - z[0];
        }
    }
    else if (flag == 2)
    {
        z[0] = (1 + (int)z[0]) % (ipar[1] - ipar[2] + 1);
    }
}

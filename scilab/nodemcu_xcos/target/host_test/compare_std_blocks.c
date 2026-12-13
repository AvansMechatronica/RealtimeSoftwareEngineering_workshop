// compare_std_blocks.c - vergelijkt target/esp32/src/scicos_std_blocks.c met de
// originele Scilab-blokfuncties (libsciscicos_blocks) op willekeurige invoer.
// Bouwen en draaien: ./run_tests.sh
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include "scicos_block4.h"
typedef void (*f4)(scicos_block*, int);
void cstblk4_m(scicos_block*,int); void nm_cstblk4_m(scicos_block*,int);
void cstblk4(scicos_block*,int); void nm_cstblk4(scicos_block*,int);
void summation(scicos_block*,int); void nm_summation(scicos_block*,int);
void gainblk(scicos_block*,int); void nm_gainblk(scicos_block*,int);
void dsslti4(scicos_block*,int); void nm_dsslti4(scicos_block*,int);
void satur(scicos_block*,int); void nm_satur(scicos_block*,int);
void multiplex(scicos_block*,int); void nm_multiplex(scicos_block*,int);
void counter(scicos_block*,int); void nm_counter(scicos_block*,int);
void sum(int*,int*,double*,double*,double*,int*,double*,int*,double*,int*,double*,int*,int*,int*,double**,int*,int*,double**,int*,int*);
void nm_sum(int*,int*,double*,double*,double*,int*,double*,int*,double*,int*,double*,int*,int*,int*,double**,int*,int*,double**,int*,int*);
static int fails=0, checks=0;
static double rnd(void){ return (rand()/(double)RAND_MAX)*20-10; }
static void cmp(const char*name, double*a, double*b, int n){ for(int i=0;i<n;i++){ checks++; if (fabs(a[i]-b[i])>1e-12){ fails++; printf("VERSCHIL %s[%d]: scilab %.15g eigen %.15g\n", name,i,a[i],b[i]); } } }

/* block met nin ingangen (rijen ri, 1 kolom) en nout uitgangen */
typedef struct { scicos_block b; double in[4][8]; double out[4][8]; void*ip[4]; void*op[4]; int insz[12]; int outsz[12]; void *work; double z[8]; double xd[1]; double x[1]; double g[1]; int mode[1]; } TB;
static void setup(TB*t,int nin,const int*ri,int nout,const int*ro){
  memset(t,0,sizeof(*t)); t->b.nin=nin; t->b.nout=nout; t->b.insz=t->insz; t->b.outsz=t->outsz; t->b.inptr=t->ip; t->b.outptr=t->op;
  for(int i=0;i<nin;i++){ t->ip[i]=t->in[i]; t->insz[i]=ri[i]; t->insz[nin+i]=1; t->insz[2*nin+i]=10; for(int k=0;k<8;k++) t->in[i][k]=rnd(); }
  for(int i=0;i<nout;i++){ t->op[i]=t->out[i]; t->outsz[i]=ro[i]; t->outsz[nout+i]=1; t->outsz[2*nout+i]=10; }
  t->b.work=&t->work; t->b.z=t->z; t->b.x=t->x; t->b.xd=t->xd; t->b.g=t->g; t->b.mode=t->mode; t->b.type=4; t->b.nevprt=1;
}
static void copyin(TB*d, TB*s){ memcpy(d->in,s->in,sizeof(s->in)); memcpy(d->z,s->z,sizeof(s->z)); }

int main(void){
  srand(1);
  for (int rep=0; rep<50; rep++){
    TB a,b; int ri[4], ro[4];
    /* cstblk4_m */
    { double c[3]={rnd(),rnd(),rnd()}; void*op[1]={c}; int osz[2]={3,1}; int otyp[1]={10}; ro[0]=3; setup(&a,0,ri,1,ro); setup(&b,0,ri,1,ro);
      a.b.nopar=b.b.nopar=1; a.b.oparptr=b.b.oparptr=op; a.b.oparsz=b.b.oparsz=osz; a.b.opartyp=b.b.opartyp=otyp;
      cstblk4_m(&a.b,1); nm_cstblk4_m(&b.b,1); cmp("cstblk4_m",a.out[0],b.out[0],3); }
    /* cstblk4 (CONST) */
    { double c[3]={rnd(),rnd(),rnd()}; ro[0]=3; setup(&a,0,ri,1,ro); setup(&b,0,ri,1,ro);
      a.b.rpar=b.b.rpar=c; a.b.nrpar=b.b.nrpar=3;
      cstblk4(&a.b,1); nm_cstblk4(&b.b,1); cmp("cstblk4",a.out[0],b.out[0],3); }
    /* summation nin=2,3 en nin=1 */
    for (int nin=1; nin<=3; nin++){ int ip[3]={1,-1,1}; if(rep%2) ip[0]=-1; for(int i=0;i<nin;i++) ri[i]=3; ro[0]= nin==1?1:3;
      setup(&a,nin,ri,1,ro); setup(&b,nin,ri,1,ro); copyin(&b,&a); a.b.ipar=b.b.ipar=ip; a.b.nipar=b.b.nipar=nin;
      summation(&a.b,1); nm_summation(&b.b,1); cmp("summation",a.out[0],b.out[0],ro[0]); }
    /* sum type 2 */
    for (int nin=1; nin<=3; nin++){ double rp[3]={rnd(),rnd(),rnd()}; for(int i=0;i<nin;i++) ri[i]=2; ro[0]= nin==1?1:2;
      setup(&a,nin,ri,1,ro); setup(&b,nin,ri,1,ro); copyin(&b,&a); int fl=1, nc=1, nx=0, nz=0, nt=0, nr=nin, ni=0, no=1; double t=0;
      sum(&fl,&nc,&t,0,0,&nx,0,&nz,0,&nt,rp,&nr,0,&ni,(double**)a.ip,a.insz,&nin,(double**)a.op,a.outsz,&no);
      nm_sum(&fl,&nc,&t,0,0,&nx,0,&nz,0,&nt,rp,&nr,0,&ni,(double**)b.ip,b.insz,&nin,(double**)b.op,b.outsz,&no);
      cmp("sum",a.out[0],b.out[0],ro[0]); }
    /* gainblk scalair en matrix */
    { double G=rnd(); ri[0]=3; ro[0]=3; setup(&a,1,ri,1,ro); setup(&b,1,ri,1,ro); copyin(&b,&a); a.b.rpar=b.b.rpar=&G; a.b.nrpar=b.b.nrpar=1;
      gainblk(&a.b,1); nm_gainblk(&b.b,1); cmp("gainblk-s",a.out[0],b.out[0],3); }
    { double G[6]; for(int i=0;i<6;i++)G[i]=rnd(); ri[0]=3; ro[0]=2; setup(&a,1,ri,1,ro); setup(&b,1,ri,1,ro); copyin(&b,&a); a.b.rpar=b.b.rpar=G; a.b.nrpar=b.b.nrpar=6;
      gainblk(&a.b,1); nm_gainblk(&b.b,1); cmp("gainblk-m",a.out[0],b.out[0],2); }
    /* dsslti4: nz=2 nu=1 ny=1, 20 stappen */
    { double rp[2*2+2+2+1]; for(int i=0;i<9;i++) rp[i]=rnd()/12; ri[0]=1; ro[0]=1; setup(&a,1,ri,1,ro); setup(&b,1,ri,1,ro);
      a.b.rpar=b.b.rpar=rp; a.b.nrpar=b.b.nrpar=9; a.b.nz=b.b.nz=2; a.z[0]=b.z[0]=rnd(); a.z[1]=b.z[1]=rnd();
      dsslti4(&a.b,4); nm_dsslti4(&b.b,4);
      for(int s=0;s<20;s++){ a.in[0][0]=b.in[0][0]=rnd(); dsslti4(&a.b,1); nm_dsslti4(&b.b,1); cmp("dsslti4-y",a.out[0],b.out[0],1);
        dsslti4(&a.b,2); nm_dsslti4(&b.b,2); cmp("dsslti4-z",a.z,b.z,2); }
      dsslti4(&a.b,5); nm_dsslti4(&b.b,5); }
    /* satur */
    { double rp[2]={3,-2}; ri[0]=1; ro[0]=1; setup(&a,1,ri,1,ro); setup(&b,1,ri,1,ro); a.b.rpar=b.b.rpar=rp; a.b.nrpar=b.b.nrpar=2;
      for(int s=0;s<10;s++){ a.in[0][0]=b.in[0][0]=rnd(); satur(&a.b,1); nm_satur(&b.b,1); cmp("satur",a.out[0],b.out[0],1);} }
    /* multiplex: mux 2,1 -> 3 en demux 3 -> 2,1 */
    { int r2[2]={2,1}; int r3[1]={3}; setup(&a,2,r2,1,r3); setup(&b,2,r2,1,r3); copyin(&b,&a); int ip=2; a.b.ipar=b.b.ipar=&ip; a.b.nipar=b.b.nipar=1;
      multiplex(&a.b,1); nm_multiplex(&b.b,1); cmp("mux",a.out[0],b.out[0],3);
      setup(&a,1,r3,2,r2); setup(&b,1,r3,2,r2); copyin(&b,&a); a.b.ipar=b.b.ipar=&ip; a.b.nipar=b.b.nipar=1;
      multiplex(&a.b,1); nm_multiplex(&b.b,1); cmp("demux1",a.out[0],b.out[0],2); cmp("demux2",a.out[1],b.out[1],1); }
    /* counter */
    for (int rule=1; rule<=2; rule++){ int ip[3]={rule,5,1}; ro[0]=1; setup(&a,0,ri,1,ro); setup(&b,0,ri,1,ro); a.b.ipar=b.b.ipar=ip; a.b.nipar=b.b.nipar=3; a.b.nz=b.b.nz=1;
      for(int s=0;s<12;s++){ counter(&a.b,1); nm_counter(&b.b,1); cmp("counter",a.out[0],b.out[0],1); counter(&a.b,2); nm_counter(&b.b,2);} }
  }
  printf("%d vergelijkingen, %d verschillen\n", checks, fails); return fails!=0; }

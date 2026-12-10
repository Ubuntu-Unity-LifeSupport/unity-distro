/* probe N DELAY_US - UNITY-20261202-006: the idle monitor's X requests without the daemon.
 * Each round: reset the idle counter, wait DELAY_US, create a 300 ms positive-transition alarm and query the
 * counter (one batch, as make_watch does), then send nothing for 2 s. If no alarm arrived, send one NoOperation
 * and see whether the alarm arrives then. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <poll.h>
#include <time.h>
#include <X11/Xlib.h>
#include <X11/extensions/sync.h>
static double now(void){struct timespec t;clock_gettime(CLOCK_MONOTONIC,&t);return t.tv_sec*1e3+t.tv_nsec/1e6;}
static XSyncAlarm pa; static Display *d; static int evb;
static int got(XSyncAlarm a,int ms){double end=now()+ms;for(;;){
  while(XEventsQueued(d,QueuedAfterReading)){XEvent e;XNextEvent(d,&e);
    if(e.type==evb+XSyncAlarmNotify){XSyncAlarmNotifyEvent*n=(void*)&e;if(n->alarm==a&&n->state==XSyncAlarmActive)return 1;}}
  double l=end-now();if(l<=0)return 0;struct pollfd p={ConnectionNumber(d),POLLIN,0};poll(&p,1,(int)l+1);}}
static XSyncAlarm mk(XSyncCounter c,XSyncTestType t,int v,Bool ev){XSyncAlarmAttributes a;memset(&a,0,sizeof a);
  a.trigger.counter=c;a.trigger.value_type=XSyncAbsolute;a.trigger.test_type=t;a.events=ev;
  XSyncIntToValue(&a.delta,0);XSyncIntToValue(&a.trigger.wait_value,v);
  return XSyncCreateAlarm(d,XSyncCACounter|XSyncCAValueType|XSyncCATestType|XSyncCAValue|XSyncCADelta|XSyncCAEvents,&a);}
int main(int c,char**v){int n=atoi(v[1]),us=atoi(v[2]),mode=v[3][0],eb,M,m,nc,i,ok=0,late=0,lost=0,zero=0,mz=0;XSyncCounter id=0;
  d=XOpenDisplay(NULL);XSyncQueryExtension(d,&evb,&eb);XSyncInitialize(d,&M,&m);
  XSyncSystemCounter*s=XSyncListSystemCounters(d,&nc);for(i=0;i<nc;i++)if(!strcmp(s[i].name,"IDLETIME"))id=s[i].counter;
  mk(id,XSyncNegativeTransition,1,False);XSync(d,False);
  for(i=0;i<n;i++){XSyncValue q;XResetScreenSaver(d);XSync(d,False);if(us)usleep(us);
    XSyncAlarm a;int z=1;if(mode=='p'){if(!pa){pa=mk(id,XSyncPositiveTransition,300,True);XSync(d,False);usleep(700000);while(XPending(d)){XEvent e;XNextEvent(d,&e);}XResetScreenSaver(d);XSync(d,False);}a=pa;}
    else{a=mk(id,XSyncPositiveTransition,300,True);XSyncQueryCounter(d,id,&q);z=XSyncValueLow32(q);}
    if(mode=='w'){usleep(100000);XNoOp(d);XFlush(d);}
    if(z==0)zero++;
    if(got(a,1200))ok++;else{if(z==0)mz++;XNoOp(d);XFlush(d);if(got(a,500))late++;else lost++;}
    if(mode=='p'){XSyncAlarmAttributes x;XSyncChangeAlarm(d,a,0,&x);}else XSyncDestroyAlarm(d,a);XSync(d,False);}
  printf("mode=%c delay_us=%d rounds=%d fired=%d only_after_wake=%d lost=%d | query==0: %d, of the misses: %d\n",mode,us,n,ok,late,lost,zero,mz);}

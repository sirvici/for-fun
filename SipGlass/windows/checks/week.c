#include "../model.h"
#include <stdio.h>
#include <assert.h>
#include <string.h>
/* Verify the schedule against minute-by-minute shifts marked on a weekly grid. */
int main(void) {
    Options o=defaults();
    o.workOnly=true;
    const int hours[][2]={{420,960},{1320,360},{530,144},{0,615},{760,0},{1439,0},{0,1},{60,59}};
    for(unsigned pair=0;pair<sizeof hours/sizeof hours[0];pair++){
        o.start=hours[pair][0];o.end=hours[pair][1];
        for(int mask=1;mask<128;mask++) {
            o.days=mask;
            bool active[7*1440]={0};
            for(int d=0;d<7;d++) if(mask & (1<<d)) {
                int len=(1440+o.end-o.start)%1440;
                for(int k=0;k<len;k++)active[(d*1440+o.start+k)%(7*1440)]=true;
            }
            for(int i=0;i<10080;i++) {
                Moment m={ 500+i/1440,i/1440,(i%1440)*60,i*60 };
                assert((shift_id(&o,m)!=INACTIVE)==active[i]);
            }
        }
    }
    o=defaults();
    for(int n=1;n<=120;n++){
        o.interval=n;
        Timer t={0};Moment m={ 1,1,10,11 };
        advance(&t,&o,m);
        for(int k=0;k<=n*60+2;k++){
            assert(advance(&t,&o,m)==(k==n*60));
            assert(remaining(&t,m)==(k>n*60?0:n*60-k));
            m.now++;m.time++;
        }
        assert(t.state==DUE);
        drink(&t,&o,m);
        assert(t.drinks==1 && remaining(&t,m)==n*60);
    }
    puts("Passed: all 120 intervals and 10,241,280 schedule comparisons.");
}

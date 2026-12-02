#ifndef ARES_TEST_FIXTURE_PHASE_H
#define ARES_TEST_FIXTURE_PHASE_H
#import <Foundation/Foundation.h>
#include <stdio.h>
static inline void AresFixturePhase(NSString *phase){
    fprintf(stderr,"ARES_FIXTURE_PHASE %s\n",phase.UTF8String);fflush(stderr);
    NSURL *documents=[NSFileManager.defaultManager URLsForDirectory:NSDocumentDirectory inDomains:NSUserDomainMask].firstObject;
    if(documents)[phase writeToURL:[documents URLByAppendingPathComponent:@"ares-test-phase.txt"] atomically:YES encoding:NSUTF8StringEncoding error:nil];
}
#endif

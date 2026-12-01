#import <Foundation/Foundation.h>
#import "AresMethodPolicy.h"
#import "AresTextPolicy.h"
#include <assert.h>
#include <stdio.h>

@interface AresFixtureBase:NSObject
- (BOOL)flag;
- (void)baseOnly;
@end
@implementation AresFixtureBase
- (BOOL)flag{return NO;}
- (void)baseOnly{}
@end
@interface AresFixtureChild:AresFixtureBase
- (BOOL)flag;
@end
@implementation AresFixtureChild
- (BOOL)flag{return YES;}
@end
void TestRuntimePolicy(void){
    Method own=class_getInstanceMethod(AresFixtureChild.class,@selector(flag));
    Method inherited=class_getInstanceMethod(AresFixtureBase.class,@selector(baseOnly));
    Method m=NULL;
    assert(AresFindOwnMethod(AresFixtureChild.class,@selector(flag),method_getTypeEncoding(own),AresFixtureBase.class,&m)==ARES_READY && m==own);
    assert(AresFindOwnMethod(AresFixtureChild.class,@selector(baseOnly),method_getTypeEncoding(inherited),AresFixtureBase.class,&m)==ARES_METHOD_MISSING && !m);
    assert(AresFindOwnMethod(AresFixtureChild.class,@selector(flag),"incorrect",AresFixtureBase.class,&m)==ARES_ABI_CHANGED && !m);
    assert(AresFindOwnMethod(AresFixtureChild.class,@selector(flag),method_getTypeEncoding(own),NSString.class,&m)==ARES_ABI_CHANGED);
    assert(AresFindOwnMethod(Nil,@selector(flag),"B16@0:8",NSObject.class,&m)==ARES_CLASS_MISSING);
    // Equal IMP but distinct own Method must remain eligible.
    SEL dynamic=NSSelectorFromString(@"aresFixtureDynamic");
    assert(class_addMethod(AresFixtureBase.class,dynamic,method_getImplementation(inherited),method_getTypeEncoding(inherited)));
    assert(AresFindOwnMethod(AresFixtureChild.class,dynamic,method_getTypeEncoding(inherited),NSObject.class,&m)==ARES_METHOD_MISSING);
    assert(class_addMethod(AresFixtureChild.class,dynamic,method_getImplementation(inherited),method_getTypeEncoding(inherited)));
    assert(AresFindOwnMethod(AresFixtureChild.class,dynamic,method_getTypeEncoding(inherited),NSObject.class,&m)==ARES_READY && m);
    assert(AresCopyablePostText(@"  Пример\nтекста  ",NO,YES));
    assert(!AresCopyablePostText(@" \n ",NO,YES));
    assert(!AresCopyablePostText(@"Текст",YES,YES));
    assert(!AresCopyablePostText(@"Текст",NO,NO));
    assert(!AresCopyablePostText(@42,NO,YES));
    assert(!AresCopyablePostText([@"" stringByPaddingToLength:65537 withString:@"x" startingAtIndex:0],NO,YES));
    assert(AresPostTextStillMatches(@"Текст",@"Текст",NO,YES));
    assert(!AresPostTextStillMatches(@"Старый",@"Новый",NO,YES));
    assert(!AresPostTextStillMatches(@"Текст",@"Текст",NO,NO));
    puts("PASS: own method identity, inheritance, ABI checks, visible post snapshot and stale text rejection");
}

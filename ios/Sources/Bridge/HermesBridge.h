#import <Foundation/Foundation.h>

@interface HermesBridge : NSObject
- (instancetype)init;
- (void)execute;
- (NSDictionary *)getPageTree;
@end

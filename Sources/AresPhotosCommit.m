#import "AresPhotosCommit.h"
#import "AresPhotoFilePolicy.h"
#import "AresVideoFilePolicy.h"
#import <Photos/Photos.h>
BOOL AresCommitValidatedPhotosFiles(NSArray<NSURL *> *files,AresPhotosKind kind,AresPhotosCompletion completion){
    if(!NSThread.isMainThread || !completion || ![files isKindOfClass:NSArray.class] || !files.count ||
       (kind!=AresPhotosKindPhoto && kind!=AresPhotosKindVideo) ||
       (kind==AresPhotosKindVideo?files.count!=1:files.count>AresPhotoBatchLimit()))return NO;
    PHAuthorizationStatus status=[PHPhotoLibrary authorizationStatusForAccessLevel:PHAccessLevelAddOnly];
    if(status!=PHAuthorizationStatusAuthorized && status!=PHAuthorizationStatusLimited)return NO;
    NSArray *sources=[files copy];
    NSMutableSet *seen=[NSMutableSet set];
    uint64_t accumulated=0;
    for(id item in sources){
        if(![item isKindOfClass:NSURL.class])return NO;
        NSURL *url=item;
        if(!url.isFileURL || [seen containsObject:url])return NO;
        NSString *ext=url.pathExtension.lowercaseString;
        if(kind==AresPhotosKindPhoto){
            if(![@[@"jpg",@"png",@"heic"] containsObject:ext])return NO;
        }else if(![@[@"mp4",@"mov"] containsObject:ext])return NO;
        NSNumber *size=nil,*regular=nil,*link=nil;
        if(![url getResourceValue:&size forKey:NSURLFileSizeKey error:nil] ||
           ![url getResourceValue:&regular forKey:NSURLIsRegularFileKey error:nil] || !regular.boolValue ||
           ![url getResourceValue:&link forKey:NSURLIsSymbolicLinkKey error:nil] || link.boolValue ||
           !size.unsignedLongLongValue)return NO;
        uint64_t bytes=size.unsignedLongLongValue;
        if(kind==AresPhotosKindPhoto){
            if(!AresPhotoBatchCanAppend(accumulated,bytes))return NO;
        }else if(bytes>AresVideoFileLimit())return NO;
        accumulated+=bytes;[seen addObject:url];
    }
    __block NSUInteger requested=0;
    [PHPhotoLibrary.sharedPhotoLibrary performChanges:^{
        for(NSURL *url in sources){
            PHAssetCreationRequest *request=[PHAssetCreationRequest creationRequestForAsset];
            if(!request)continue;
            PHAssetResourceCreationOptions *options=[PHAssetResourceCreationOptions new];
            options.shouldMoveFile=NO;
            [request addResourceWithType:kind==AresPhotosKindPhoto?PHAssetResourceTypePhoto:PHAssetResourceTypeVideo fileURL:url options:options];
            if(request.placeholderForCreatedAsset.localIdentifier.length)requested++;
        }
    } completionHandler:^(BOOL success,NSError *error){
        dispatch_async(dispatch_get_main_queue(),^{completion(success && requested==sources.count,requested,error);});
    }];
    return YES;
}

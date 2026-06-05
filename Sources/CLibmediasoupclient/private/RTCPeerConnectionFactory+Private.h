#if __has_include(<WebRTC/RTCPeerConnectionFactory.h>)
#import <WebRTC/RTCPeerConnectionFactory.h>
#else
#import "sdk/objc/api/peerconnection/RTCPeerConnectionFactory.h"
#endif

#include "api/peer_connection_interface.h"
#include "api/scoped_refptr.h"
#include "rtc_base/thread.h"

NS_ASSUME_NONNULL_BEGIN

@interface RTC_OBJC_TYPE(RTCPeerConnectionFactory) ()

@property(nonatomic, readonly)
    webrtc::scoped_refptr<webrtc::PeerConnectionFactoryInterface> nativeFactory;
@property(nonatomic, readonly) webrtc::Thread *signalingThread;
@property(nonatomic, readonly) webrtc::Thread *workerThread;
@property(nonatomic, readonly) webrtc::Thread *networkThread;

@end

NS_ASSUME_NONNULL_END

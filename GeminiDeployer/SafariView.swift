import SafariServices

protocol WebViewModel {
    func showWebView(url:URL,baseVC:UIViewController) async
}


class SFSafariVCModel: NSObject, WebViewModel ,SFSafariViewControllerDelegate {
    
    var safariDismissCompletion: (() -> Void)?
    
    // 会await直到关闭
    func showWebView(url:URL,baseVC:UIViewController) async {
        
        let config = SFSafariViewController.Configuration()
        config.entersReaderIfAvailable = true
        config.barCollapsingEnabled = true
        
        let safariVC = SFSafariViewController(url: url, configuration: config)
        safariVC.delegate = self
        safariVC.dismissButtonStyle = .close
        safariVC.modalPresentationStyle = .fullScreen
        
        baseVC.present(safariVC, animated: true)
        
        await withCheckedContinuation { (continuation:CheckedContinuation<Void, Never>) in
            // 设置关闭后的回调
            self.safariDismissCompletion = {
                continuation.resume(returning: ())
            }
        }
    }
    
    // 代理方法
    func safariViewControllerDidFinish(_ controller: SFSafariViewController) {
        // 执行回调
        safariDismissCompletion?()
    }
}

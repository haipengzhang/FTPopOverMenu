//
//  ShareViewController.swift
//  EVShareExtension
//
//  Created by dai simon on 2024/10/15.
//

import UIKit
import Social

let kAppGroupName = "group.com.truesight"
// 必须添加shareExtension，用于App判断是否分享导入唤醒
let kAppURL = "com.truesight.evoto://shareExtension"

class ShareViewController: SLComposeServiceViewController {

    /// appGroup的文件夹地址
    let appGroupURL: URL? = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: kAppGroupName)
    
    /// 根视图
    let rootView = UIView()
    
    /// 替换根视图
    override func loadView() { view = rootView }

    /// viewDidLoad
    override func viewDidLoad() {
        super.viewDidLoad()

        // 弹窗
        getShareURLs { shareURLs, count in
            let confirmAction = UIAlertAction(title: NSLocalizedString("evoto_ipad_I understand", comment: ""), style: .default) { _ in
                self.finishShare()
            }
            guard let shareExtensionDirectory = self.appGroupURL?.appendingPathComponent("shareExtension/") else {
                return
            }
            // 兜底弹窗
            guard shareURLs.count > 0 else {
                let alertController = UIAlertController(title: "Evoto", message: String(format: NSLocalizedString("Photo sharing failed for %d image", comment: ""), count), preferredStyle: .alert)
                alertController.addAction(confirmAction)
                self.present(alertController, animated: true)
                return
            }
            // 创建文件夹
            if !FileManager.default.fileExists(atPath: shareExtensionDirectory.path) {
                do {
                    try FileManager.default.createDirectory(at: shareExtensionDirectory, withIntermediateDirectories: true)
                } catch {
                    print("⚠️⚠️⚠️create shareExtensionDirectory error = \(error)")
                }
            }
            var nameDic : [String: Int] = [:]
            // 移动文件到appGroup
            for url in shareURLs {
                // 从相册分享多张图，可能出现文件名重复的情况
                var lastPathComponent = url.lastPathComponent
                let pathExtension = url.pathExtension
                let existCount = nameDic[lastPathComponent] ?? 0
                nameDic.updateValue(existCount + 1, forKey: lastPathComponent)
                if existCount > 0 {
                    let name = lastPathComponent.replacingOccurrences(of: "." + pathExtension, with: "")
                    lastPathComponent = "\(name)(\(existCount)).\(pathExtension)"
                }
                
                let saveURL = shareExtensionDirectory.appendingPathComponent(lastPathComponent)
                do {
                    try FileManager.default.copyItem(at: url, to: saveURL)
                } catch {
                    print("⚠️⚠️⚠️moveItem，url = \(url), error = \(error)")
                }
            }
            // 弹窗
            let alertController = UIAlertController(title: "Evoto", message: NSLocalizedString("Shared photos will be imported the next time you start Evoto", comment: ""), preferredStyle: .alert)
            let openAction = UIAlertAction(title: NSLocalizedString("Start Evoto Now", comment: ""), style: .default) { _ in
                let url = URL(string: kAppURL)!
//                self.extensionContext?.open(url)
                self.rootView.window?.windowScene?.open(url, options: nil)
                self.finishShare()
            }
            alertController.addAction(confirmAction)
            alertController.addAction(openAction)
            self.present(alertController, animated: true)
        }
    }
    
    /// 获取文件
    func getShareURLs(completion: @escaping (_ shareURLs: [URL], _ count: Int) -> Void) {
        guard let extensionContext = extensionContext else {
            completion([], 0)
            return
        }
        let group = DispatchGroup()
        let operationQueue = OperationQueue()
        operationQueue.maxConcurrentOperationCount = 10
        var count = 0
        var shareURLs: [URL] = []
        for inputItem in extensionContext.inputItems {
            if let inputItem = inputItem as? NSExtensionItem, let attachments = inputItem.attachments {
                for itemProvider in attachments {
                    autoreleasepool {
                        if itemProvider.hasItemConformingToTypeIdentifier("public.image") {
                            group.enter()
                            operationQueue.addOperation {
                                // 下载item
                                count += 1
                                itemProvider.loadItem(forTypeIdentifier: "public.image") { url, error in
                                    if let url = url as? URL {
                                        shareURLs.append(url)
                                    } else {
                                        print("⚠️⚠️⚠️getShareURLs：url = \(String(describing: url)), error = \(String(describing: error))")
                                    }
                                    group.leave()
                                }
                            }
                        }
                    }
                }
            }
        }
        // 全部下载完成
        group.notify(queue: .main, work: DispatchWorkItem(block: {
            completion(shareURLs, count)
        }))
    }
    
    /// 结束分享
    func finishShare() {
        self.extensionContext!.completeRequest(returningItems: [], completionHandler: nil)
    }

    // MARK: Other
    override func isContentValid() -> Bool {
        // Do validation of contentText and/or NSExtensionContext attachments here
        return true
    }

    override func didSelectPost() {
        // This is called after the user selects Post. Do the upload of contentText and/or NSExtensionContext attachments.
    
        // Inform the host that we're done, so it un-blocks its UI. Note: Alternatively you could call super's -didSelectPost, which will similarly complete the extension context.
        self.extensionContext!.completeRequest(returningItems: [], completionHandler: nil)

    }

    override func configurationItems() -> [Any]! {
        // To add configuration options via table cells at the bottom of the sheet, return an array of SLComposeSheetConfigurationItem here.
        return []
    }

}




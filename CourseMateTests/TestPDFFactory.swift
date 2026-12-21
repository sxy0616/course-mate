import Foundation
import CoreGraphics
import CoreText
import UIKit

enum TestPDFFactory {
    static func makePDF(at url: URL, pageTexts: [String]) throws {
        var mediaBox = CGRect(x: 0, y: 0, width: 500, height: 1200)
        guard let context = CGContext(url as CFURL, mediaBox: &mediaBox, nil) else {
            throw NSError(
                domain: "TestPDFFactory",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "无法创建测试 PDF 上下文"]
            )
        }

        for text in pageTexts {
            context.beginPDFPage(nil)
            if !text.isEmpty {
                let paragraphStyle = NSMutableParagraphStyle()
                paragraphStyle.lineSpacing = 2
                let attributed = NSAttributedString(
                    string: text,
                    attributes: [
                        .font: UIFont.systemFont(ofSize: 10),
                        .paragraphStyle: paragraphStyle
                    ]
                )
                let framesetter = CTFramesetterCreateWithAttributedString(attributed)
                let path = CGPath(rect: CGRect(x: 20, y: 20, width: 460, height: 1160), transform: nil)
                let frame = CTFramesetterCreateFrame(framesetter, CFRange(location: 0, length: 0), path, nil)
                CTFrameDraw(frame, context)
            }
            context.endPDFPage()
        }

        context.closePDF()
    }
}

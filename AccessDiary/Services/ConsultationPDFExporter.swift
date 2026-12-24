import AccessDiaryCore
import Foundation
import UIKit

enum ConsultationPDFExporter {
    private static let filePrefix = "AccessDiary-Summary-"

    /// PDFs wait in temporary storage while they are shared. Erase All must not leave them behind.
    static func deleteSavedPDFs() throws {
        let files = FileManager.default
        for file in try files.contentsOfDirectory(at: files.temporaryDirectory, includingPropertiesForKeys: nil)
        where file.lastPathComponent.hasPrefix(filePrefix) && file.pathExtension == "pdf" {
            try files.removeItem(at: file)
        }
    }

    /// Fits a photo inside its space on the page without changing its shape.
    static func photoSize(for size: CGSize, within limit: CGSize = CGSize(width: 220, height: 180)) -> CGSize {
        guard size.width > 0, size.height > 0 else { return limit }
        let scale = min(limit.width / size.width, limit.height / size.height)
        return CGSize(width: (size.width * scale).rounded(), height: (size.height * scale).rounded())
    }

    static func exportPDF(from report: ConsultationReport) async throws -> URL {
        try await Task.detached(priority: .userInitiated) {
            let usesLetter = Locale.current.measurementSystem == .us
            let pageRect = CGRect(origin: .zero, size: usesLetter ? CGSize(width: 612, height: 792) : CGSize(width: 595, height: 842))
            let margin: CGFloat = 44
            let contentWidth = pageRect.width - margin * 2

            let renderer = UIGraphicsPDFRenderer(bounds: pageRect)
            let data = renderer.pdfData { context in
                var y: CGFloat = margin

                // The page is always white, so these must not adapt to Dark Mode.
                let bodyColor = UIColor.black
                let secondaryColor = UIColor(white: 0.33, alpha: 1)

                var pageNumber = 0

                func beginPage() {
                    context.beginPage()
                    pageNumber += 1
                    y = margin
                    NSString(string: "Page \(pageNumber)").draw(
                        at: CGPoint(x: margin, y: pageRect.height - margin + 12),
                        withAttributes: [.font: UIFont.systemFont(ofSize: 9), .foregroundColor: secondaryColor]
                    )
                }

                func beginNewPageIfNeeded(neededHeight: CGFloat) {
                    if y + neededHeight > pageRect.height - margin {
                        beginPage()
                    }
                }

                func drawText(_ text: String, font: UIFont, color: UIColor = bodyColor, spacingAfter: CGFloat = 6, indent: CGFloat = 0, keepWithNext: CGFloat = 0) {
                    let paragraph = NSMutableParagraphStyle()
                    paragraph.lineBreakMode = .byWordWrapping
                    paragraph.lineSpacing = 2

                    let attributes: [NSAttributedString.Key: Any] = [
                        .font: font,
                        .foregroundColor: color,
                        .paragraphStyle: paragraph
                    ]
                    let bounding = NSString(string: text).boundingRect(
                        with: CGSize(width: contentWidth - indent, height: .greatestFiniteMagnitude),
                        options: [.usesLineFragmentOrigin, .usesFontLeading],
                        attributes: attributes,
                        context: nil
                    )
                    // A note longer than a whole page is split, or its end would be lost.
                    if bounding.height > pageRect.height - margin * 2 {
                        let middle = text.index(text.startIndex, offsetBy: text.count / 2)
                        let split = text[..<middle].lastIndex(where: \.isWhitespace) ?? middle
                        drawText(String(text[..<split]), font: font, color: color, spacingAfter: 0, indent: indent)
                        drawText(String(text[split...].drop(while: \.isWhitespace)), font: font, color: color, spacingAfter: spacingAfter, indent: indent)
                        return
                    }
                    beginNewPageIfNeeded(neededHeight: bounding.height + spacingAfter + keepWithNext)
                    NSString(string: text).draw(
                        in: CGRect(x: margin + indent, y: y, width: contentWidth - indent, height: bounding.height + 2),
                        withAttributes: attributes
                    )
                    y += ceil(bounding.height) + spacingAfter
                }

                beginPage()

                let dateFormatter = DateFormatter()
                dateFormatter.dateStyle = .medium
                dateFormatter.timeStyle = .none

                let headingColor = UIColor(red: 0.00, green: 0.32, blue: 0.70, alpha: 1)

                drawText("AccessDiary Summary", font: .systemFont(ofSize: 20, weight: .bold), color: headingColor, spacingAfter: 4)
                drawText("Made on \(dateFormatter.string(from: report.generatedAt)), on this person's own device", font: .systemFont(ofSize: 10, weight: .medium), color: secondaryColor, spacingAfter: 10)
                drawText(report.disclaimer, font: .italicSystemFont(ofSize: 10), color: secondaryColor, spacingAfter: 16)

                if !report.goals.isEmpty {
                    drawText("Personal Goals", font: .systemFont(ofSize: 15, weight: .bold), color: headingColor, spacingAfter: 8, keepWithNext: 40)
                    for goal in report.goals {
                        let placeSuffix = goal.relatedPlaceName.map { " (\($0))" } ?? ""
                        drawText("• \(goal.isSample ? "[Sample] " : "")\(goal.title) — \(goal.statusLabel)\(placeSuffix)", font: .systemFont(ofSize: 11, weight: .semibold), spacingAfter: 3)
                        if !goal.preferredStrategy.isEmpty {
                            drawText("How: \(goal.preferredStrategy)", font: .systemFont(ofSize: 10), color: secondaryColor, spacingAfter: 6, indent: 12)
                        }
                    }
                    y += 8
                }

                for section in report.placeSections {
                    drawText("\(section.placeName) (\(section.categoryName))", font: .systemFont(ofSize: 16, weight: .bold), color: headingColor, spacingAfter: 6, keepWithNext: 110)

                    for warning in section.uncertainWarnings {
                        drawText("Support Note: \(warning)", font: .systemFont(ofSize: 10.5, weight: .semibold), color: UIColor(red: 0.58, green: 0.31, blue: 0.02, alpha: 1), spacingAfter: 6, indent: 8)
                    }

                    if section.visits.isEmpty {
                        drawText("No visits recorded yet.", font: .systemFont(ofSize: 10), color: secondaryColor, indent: 8)
                    }

                    for visit in section.visits {
                        drawText("\(visit.isSample ? "[Sample] " : "")\(visit.title) — \(dateFormatter.string(from: visit.visitedAt))", font: .systemFont(ofSize: 13, weight: .semibold), spacingAfter: 4, keepWithNext: 60)
                        var meta: [String] = []
                        if !visit.mobilityAidSummary.isEmpty {
                            meta.append("Equipment: \(visit.mobilityAidSummary)")
                        }
                        if !visit.energyContextLabel.isEmpty {
                            meta.append("Energy: \(visit.energyContextLabel)")
                        }
                        if !meta.isEmpty {
                            drawText(meta.joined(separator: "  •  "), font: .systemFont(ofSize: 10), color: secondaryColor, spacingAfter: 4, indent: 8)
                        }
                        if !visit.contextNote.isEmpty {
                            drawText("Conditions: \(visit.contextNote)", font: .systemFont(ofSize: 10), color: secondaryColor, spacingAfter: 6, indent: 8)
                        }

                        for enc in visit.encounters {
                            drawText("• \(enc.stageName): \(enc.activityAttempted) [\(enc.outcomeLabel)]", font: .systemFont(ofSize: 11, weight: .semibold), spacingAfter: 3, indent: 8, keepWithNext: 30)
                            if !enc.barriers.isEmpty {
                                drawText("Barriers: \(enc.barriers.joined(separator: "; "))", font: .systemFont(ofSize: 10), color: UIColor(red: 0.75, green: 0.22, blue: 0.17, alpha: 1), spacingAfter: 2, indent: 18)
                            }
                            if !enc.facilitators.isEmpty {
                                drawText("Facilitators: \(enc.facilitators.joined(separator: "; "))", font: .systemFont(ofSize: 10), color: UIColor(red: 0.09, green: 0.48, blue: 0.34, alpha: 1), spacingAfter: 2, indent: 18)
                            }
                            if !enc.notes.isEmpty {
                                drawText("Notes: \(enc.notes)", font: .systemFont(ofSize: 10), spacingAfter: 2, indent: 18)
                            }
                            if !enc.futureConsideration.isEmpty {
                                drawText("Next time: \(enc.futureConsideration)", font: .systemFont(ofSize: 10, weight: .medium), color: secondaryColor, spacingAfter: 4, indent: 18)
                            }

                            for photo in enc.photos {
                                if let uiImage = UIImage(data: photo.imageData) {
                                    let drawSize = photoSize(for: uiImage.size)
                                    beginNewPageIfNeeded(neededHeight: drawSize.height + 28)
                                    uiImage.draw(in: CGRect(x: margin + 18, y: y, width: drawSize.width, height: drawSize.height))
                                    y += drawSize.height + 4
                                    let captionText = photo.caption.isEmpty ? photo.accessibilityDescription : photo.caption
                                    if !captionText.isEmpty {
                                        drawText(captionText, font: .systemFont(ofSize: 9), color: secondaryColor, spacingAfter: 6, indent: 18)
                                    }
                                }
                            }
                        }
                        y += 6
                    }
                    y += 8
                }
            }

            let day = report.generatedAt.formatted(.iso8601.year().month().day())
            let fileName = "\(filePrefix)\(day).pdf"
            let url = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
            try data.write(to: url, options: .atomic)
            return url
        }.value
    }
}

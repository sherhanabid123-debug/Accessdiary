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
            let pageRect = CGRect(x: 0, y: 0, width: 612, height: 792) // US Letter
            let margin: CGFloat = 44
            let contentWidth = pageRect.width - margin * 2

            let renderer = UIGraphicsPDFRenderer(bounds: pageRect)
            let data = renderer.pdfData { context in
                var y: CGFloat = margin

                // The page is always white, so these must not adapt to Dark Mode.
                let bodyColor = UIColor.black
                let secondaryColor = UIColor(white: 0.33, alpha: 1)

                func beginNewPageIfNeeded(neededHeight: CGFloat) {
                    if y + neededHeight > pageRect.height - margin {
                        context.beginPage()
                        y = margin
                    }
                }

                func drawText(_ text: String, font: UIFont, color: UIColor = bodyColor, spacingAfter: CGFloat = 6, indent: CGFloat = 0) {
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
                    beginNewPageIfNeeded(neededHeight: bounding.height + spacingAfter)
                    NSString(string: text).draw(
                        in: CGRect(x: margin + indent, y: y, width: contentWidth - indent, height: bounding.height + 2),
                        withAttributes: attributes
                    )
                    y += ceil(bounding.height) + spacingAfter
                }

                context.beginPage()

                let dateFormatter = DateFormatter()
                dateFormatter.dateStyle = .medium
                dateFormatter.timeStyle = .none

                let teal = UIColor(red: 0.05, green: 0.44, blue: 0.44, alpha: 1)

                drawText("AccessDiary — Personal Experience & Rehabilitation Summary", font: .systemFont(ofSize: 20, weight: .bold), color: teal, spacingAfter: 4)
                drawText("Generated on \(dateFormatter.string(from: report.generatedAt)) • Stored and exported offline", font: .systemFont(ofSize: 10, weight: .medium), color: secondaryColor, spacingAfter: 10)
                drawText(report.disclaimer, font: .italicSystemFont(ofSize: 10), color: secondaryColor, spacingAfter: 16)

                if !report.goals.isEmpty {
                    drawText("Personal Functional Goals", font: .systemFont(ofSize: 15, weight: .bold), color: teal, spacingAfter: 8)
                    for goal in report.goals {
                        let placeSuffix = goal.relatedPlaceName.map { " (\($0))" } ?? ""
                        drawText("• \(goal.isSample ? "[Sample] " : "")\(goal.title) — \(goal.statusLabel)\(placeSuffix)", font: .systemFont(ofSize: 11, weight: .semibold), spacingAfter: 3)
                        if !goal.preferredStrategy.isEmpty {
                            drawText("Preferred strategy: \(goal.preferredStrategy)", font: .systemFont(ofSize: 10), color: secondaryColor, spacingAfter: 6, indent: 12)
                        }
                    }
                    y += 8
                }

                for section in report.placeSections {
                    drawText("\(section.placeName) (\(section.categoryName))", font: .systemFont(ofSize: 16, weight: .bold), color: teal, spacingAfter: 6)

                    for warning in section.uncertainWarnings {
                        drawText("Support Note: \(warning)", font: .systemFont(ofSize: 10.5, weight: .semibold), color: UIColor(red: 0.72, green: 0.38, blue: 0.04, alpha: 1), spacingAfter: 6, indent: 8)
                    }

                    for visit in section.visits {
                        drawText("\(visit.isSample ? "[Sample] " : "")\(visit.title) — \(dateFormatter.string(from: visit.visitedAt))", font: .systemFont(ofSize: 13, weight: .semibold), spacingAfter: 4)
                        var meta: [String] = ["Energy: \(visit.energyContextLabel)"]
                        if !visit.mobilityAidSummary.isEmpty {
                            meta.insert("Context: \(visit.mobilityAidSummary)", at: 0)
                        }
                        drawText(meta.joined(separator: "  •  "), font: .systemFont(ofSize: 10), color: secondaryColor, spacingAfter: 4, indent: 8)
                        if !visit.contextNote.isEmpty {
                            drawText("Conditions: \(visit.contextNote)", font: .systemFont(ofSize: 10), color: secondaryColor, spacingAfter: 6, indent: 8)
                        }

                        for enc in visit.encounters {
                            drawText("• \(enc.stageName): \(enc.activityAttempted) [\(enc.outcomeLabel)]", font: .systemFont(ofSize: 11, weight: .semibold), spacingAfter: 3, indent: 8)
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

            let fileName = "\(filePrefix)\(Int(Date().timeIntervalSince1970)).pdf"
            let url = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
            try data.write(to: url, options: .atomic)
            return url
        }.value
    }
}

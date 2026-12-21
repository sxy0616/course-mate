import Foundation
import PDFKit
import SwiftData

enum SampleCourseSeedError: Error, LocalizedError {
    case samplePDFMissing

    var errorDescription: String? {
        switch self {
        case .samplePDFMissing:
            return "找不到内置的示例 PDF 资料。"
        }
    }
}

@MainActor
struct SampleCourseSeeder {
    private struct LocalHandoutSpec {
        let resourceName: String
        let materialIDString: String
        let title: String
    }

    private static let localHandoutSpecs: [LocalHandoutSpec] = [
        .init(resourceName: "第01章_绪论", materialIDString: "2B000000-0000-0000-0000-000000000101", title: "第01章 绪论"),
        .init(resourceName: "第02章_物理层", materialIDString: "2B000000-0000-0000-0000-000000000102", title: "第02章 物理层"),
        .init(resourceName: "第03章_介质访问控制", materialIDString: "2B000000-0000-0000-0000-000000000103", title: "第03章 介质访问控制"),
        .init(resourceName: "第04章_数据链路控制", materialIDString: "2B000000-0000-0000-0000-000000000104", title: "第04章 数据链路控制"),
        .init(resourceName: "第05章_网络层", materialIDString: "2B000000-0000-0000-0000-000000000105", title: "第05章 网络层"),
        .init(resourceName: "第06章_传输层", materialIDString: "2B000000-0000-0000-0000-000000000106", title: "第06章 传输层"),
        .init(resourceName: "第07章_应用层", materialIDString: "2B000000-0000-0000-0000-000000000107", title: "第07章 应用层"),
        .init(resourceName: "第08章_网络安全", materialIDString: "2B000000-0000-0000-0000-000000000108", title: "第08章 网络安全")
    ]

    let paths: AppPaths
    let bundle: Bundle

    init(paths: AppPaths = .live(), bundle: Bundle = .main) {
        self.paths = paths
        self.bundle = bundle
    }

    @discardableResult
    func seedIfNeeded(context: ModelContext) throws -> Course {
        let courseID = SampleCourse.courseID
        let existingCourses = try context.fetch(
            FetchDescriptor<Course>(predicate: #Predicate { $0.id == courseID })
        )

        let course: Course
        if let existing = existingCourses.first {
            course = existing
        } else {
            let created = Course(
                id: SampleCourse.courseID,
                title: SampleCourse.title,
                summary: SampleCourse.summary
            )
            context.insert(created)
            course = created
        }

        let bundledHandouts = resolvedLocalHandouts()
        if bundledHandouts.isEmpty {
            try seedSampleMaterialIfNeeded(courseID: course.id, context: context)
        } else {
            for (index, handout) in bundledHandouts.enumerated() {
                try seedHandoutIfNeeded(handout, index: index, courseID: course.id, context: context)
            }
        }

        if context.hasChanges {
            try context.save()
        }

        return course
    }

    private func seedSampleMaterialIfNeeded(courseID: UUID, context: ModelContext) throws {
        let materialID = SampleCourse.materialID
        let existingMaterials = try context.fetch(
            FetchDescriptor<StudyMaterial>(predicate: #Predicate { $0.id == materialID })
        )
        guard existingMaterials.isEmpty else { return }

        try paths.ensureDirectoriesExist()
        let destination = paths.materialFileURL(named: SampleCourse.materialStoredFileName)
        if !FileManager.default.fileExists(atPath: destination.path) {
            guard let source = samplePDFURL() else {
                throw SampleCourseSeedError.samplePDFMissing
            }
            try FileManager.default.copyItem(at: source, to: destination)
        }

        let pageCount = (try? PDFTextExtractor().extractDocument(from: destination).pageCount) ?? 0
        let material = StudyMaterial(
            id: materialID,
            courseID: courseID,
            title: SampleCourse.materialTitle,
            storedFileName: SampleCourse.materialStoredFileName,
            pageCount: pageCount,
            importedAt: .now,
            indexStatus: MaterialIndexStatus.pending.rawValue
        )
        context.insert(material)
    }

    private func seedHandoutIfNeeded(
        _ handout: ResolvedHandout,
        index: Int,
        courseID: UUID,
        context: ModelContext
    ) throws {
        let materialID = handout.materialID
        let existingMaterials = try context.fetch(
            FetchDescriptor<StudyMaterial>(predicate: #Predicate { $0.id == materialID })
        )
        guard existingMaterials.isEmpty else { return }

        try paths.ensureDirectoriesExist()
        let storedFileName = "\(materialID.uuidString).pdf"
        let destination = paths.materialFileURL(named: storedFileName)
        if !FileManager.default.fileExists(atPath: destination.path) {
            try FileManager.default.copyItem(at: handout.sourceURL, to: destination)
        }

        let pageCount = PDFDocument(url: destination)?.pageCount ?? 0
        let material = StudyMaterial(
            id: handout.materialID,
            courseID: courseID,
            title: handout.title,
            storedFileName: storedFileName,
            pageCount: pageCount,
            importedAt: Date().addingTimeInterval(-Double(index)),
            indexStatus: MaterialIndexStatus.pending.rawValue
        )
        context.insert(material)
    }

    private struct ResolvedHandout {
        let sourceURL: URL
        let materialID: UUID
        let title: String
    }

    private func resolvedLocalHandouts() -> [ResolvedHandout] {
        Self.localHandoutSpecs.compactMap { spec in
            guard let materialID = UUID(uuidString: spec.materialIDString),
                  let sourceURL = bundle.url(forResource: spec.resourceName, withExtension: "pdf")
                    ?? bundle.url(
                        forResource: spec.resourceName,
                        withExtension: "pdf",
                        subdirectory: "LocalHandouts"
                    ) else {
                return nil
            }
            return ResolvedHandout(sourceURL: sourceURL, materialID: materialID, title: spec.title)
        }
    }

    private func samplePDFURL() -> URL? {
        if let url = bundle.url(
            forResource: SampleCourse.materialResourceName,
            withExtension: SampleCourse.materialResourceExtension
        ) {
            return url
        }
        return bundle.url(
            forResource: SampleCourse.materialResourceName,
            withExtension: SampleCourse.materialResourceExtension,
            subdirectory: "SampleCourse"
        )
    }
}

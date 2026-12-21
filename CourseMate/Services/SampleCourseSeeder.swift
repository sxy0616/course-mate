import Foundation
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

        let materialID = SampleCourse.materialID
        let existingMaterials = try context.fetch(
            FetchDescriptor<StudyMaterial>(predicate: #Predicate { $0.id == materialID })
        )

        if existingMaterials.isEmpty {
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
                id: SampleCourse.materialID,
                courseID: course.id,
                title: SampleCourse.materialTitle,
                storedFileName: SampleCourse.materialStoredFileName,
                pageCount: pageCount,
                importedAt: .now,
                indexStatus: MaterialIndexStatus.pending.rawValue
            )
            context.insert(material)
        }

        if context.hasChanges {
            try context.save()
        }

        return course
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

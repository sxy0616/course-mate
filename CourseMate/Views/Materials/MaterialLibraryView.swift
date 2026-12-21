import SwiftUI
import SwiftData
import UniformTypeIdentifiers

struct MaterialLibraryView: View {
    let course: Course

    @Environment(\.modelContext) private var modelContext
    @Environment(AppContainer.self) private var container
    @Query private var materials: [StudyMaterial]

    @State private var viewModel: MaterialLibraryViewModel?
    @State private var isFileImporterPresented = false

    init(course: Course) {
        self.course = course
        let courseID = course.id
        _materials = Query(
            filter: #Predicate<StudyMaterial> { $0.courseID == courseID },
            sort: [SortDescriptor(\StudyMaterial.importedAt, order: .reverse)]
        )
    }

    var body: some View {
        List {
            Section {
                if materials.isEmpty {
                    ContentUnavailableView(
                        "暂无课程资料",
                        systemImage: "doc.text",
                        description: Text("点击右上角「导入 PDF」添加课程资料。")
                    )
                    .listRowBackground(Color.clear)
                } else {
                    ForEach(materials) { material in
                        materialRow(material)
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                Button(role: .destructive) {
                                    viewModel?.deleteMaterial(material, context: modelContext)
                                } label: {
                                    Label("删除", systemImage: "trash")
                                }
                            }
                    }
                }
            } header: {
                Text("课程 PDF 资料")
            } footer: {
                Text("导入的 PDF 会复制到 App 沙盒，提取每页文字并建立按页索引。")
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("课程资料")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    isFileImporterPresented = true
                } label: {
                    if viewModel?.isImporting == true {
                        ProgressView()
                    } else {
                        Label("导入 PDF", systemImage: "plus")
                    }
                }
                .disabled(viewModel?.isImporting == true)
            }
        }
        .fileImporter(
            isPresented: $isFileImporterPresented,
            allowedContentTypes: [.pdf],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                guard let url = urls.first else { return }
                let modelContext = modelContext
                let course = course
                Task {
                    await viewModel?.importPDF(from: url, into: course, context: modelContext)
                }
            case .failure(let error):
                viewModel?.setImportError("选择文件失败：\(error.localizedDescription)")
            }
        }
        .alert("操作失败", isPresented: importErrorAlertBinding) {
            Button("好", role: .cancel) {
                viewModel?.clearImportError()
            }
        } message: {
            Text(viewModel?.importErrorMessage ?? "")
        }
        .task {
            if viewModel == nil {
                viewModel = MaterialLibraryViewModel(paths: container.paths, indexer: container.indexer)
            }
            await viewModel?.indexPendingMaterials(materials, context: modelContext)
        }
    }

    private var importErrorAlertBinding: Binding<Bool> {
        Binding(
            get: { viewModel?.importErrorMessage != nil },
            set: { isPresented in
                if !isPresented {
                    viewModel?.clearImportError()
                }
            }
        )
    }

    @ViewBuilder
    private func materialRow(_ material: StudyMaterial) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            NavigationLink {
                PDFReaderView(
                    title: material.title,
                    fileURL: container.paths.materialFileURL(named: material.storedFileName),
                    initialPageCount: material.pageCount
                )
            } label: {
                materialSummary(material)
            }

            if material.status == .failed {
                Text(viewModel?.indexErrorMessage(for: material) ?? "未提取到可搜索文字，该 PDF 可能是扫描版或无法解析。")
                    .font(.footnote)
                    .foregroundStyle(.red)

                Button("重试索引") {
                    guard let viewModel else { return }
                    let modelContext = modelContext
                    Task {
                        await viewModel.retryIndexing(for: material, context: modelContext)
                    }
                }
                .font(.footnote.weight(.medium))
                .buttonStyle(.bordered)
            }
        }
        .padding(.vertical, 4)
    }

    private func materialSummary(_ material: StudyMaterial) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Label(material.title, systemImage: "doc.richtext")
                    .font(.headline)
                Spacer()
                statusBadge(material.status)
            }

            HStack(spacing: 12) {
                Text(material.pageCount > 0 ? "\(material.pageCount) 页" : "页数待解析")
                Text("导入于 \(material.importedAt.formatted(date: .abbreviated, time: .shortened))")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func statusBadge(_ status: MaterialIndexStatus) -> some View {
        switch status {
        case .pending:
            statusLabel("等待索引", systemImage: "clock", color: .secondary)
        case .indexing:
            HStack(spacing: 4) {
                ProgressView()
                    .controlSize(.mini)
                Text("正在整理资料")
            }
            .font(.caption2.weight(.medium))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Color.accentColor.opacity(0.12), in: Capsule())
            .foregroundStyle(Color.accentColor)
        case .ready:
            statusLabel("可检索", systemImage: "checkmark.circle.fill", color: .green)
        case .failed:
            statusLabel("索引失败", systemImage: "exclamationmark.triangle.fill", color: .red)
        }
    }

    private func statusLabel(_ title: String, systemImage: String, color: Color) -> some View {
        Label(title, systemImage: systemImage)
            .font(.caption2.weight(.medium))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(color.opacity(0.12), in: Capsule())
            .foregroundStyle(color)
    }
}

#Preview {
    let container = AppContainer.preview()
    let context = container.modelContainer.mainContext
    let course = (try? context.fetch(FetchDescriptor<Course>()).first)
        ?? Course(title: "计算机网络", summary: "示例课程")
    return NavigationStack {
        MaterialLibraryView(course: course)
    }
    .environment(container)
    .modelContainer(container.modelContainer)
}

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

    private var readyCount: Int {
        materials.filter { $0.status == .ready }.count
    }

    private var totalPageCount: Int {
        materials.reduce(0) { $0 + $1.pageCount }
    }

    var body: some View {
        List {
            if materials.isEmpty {
                emptyRow
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: 8, leading: 20, bottom: 8, trailing: 20))
            } else {
                summaryRow
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: 8, leading: 20, bottom: 4, trailing: 20))

                ForEach(materials) { material in
                    materialRow(material)
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                        .listRowInsets(EdgeInsets(top: 6, leading: 20, bottom: 6, trailing: 20))
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button(role: .destructive) {
                                viewModel?.deleteMaterial(material, context: modelContext)
                            } label: {
                                Label("删除", systemImage: "trash")
                            }
                        }
                }

                footerRow
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: 4, leading: 20, bottom: 24, trailing: 20))
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .contentMargins(.bottom, 24, for: .scrollContent)
        .appBackground()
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
                .accessibilityLabel("导入 PDF")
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

    // MARK: - 顶部摘要

    private var summaryRow: some View {
        HStack(spacing: 12) {
            IconTile(systemName: "doc.on.doc.fill", tint: AppTheme.accent, size: 40)
            VStack(alignment: .leading, spacing: 3) {
                Text("共 \(materials.count) 份资料 · \(totalPageCount) 页")
                    .font(.subheadline.weight(.semibold))
                Text("\(readyCount) 份已建立可检索索引")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .appCard(padding: 14)
    }

    private var emptyRow: some View {
        VStack(spacing: 14) {
            IconTile(systemName: "doc.text", tint: AppTheme.accent, size: 60)
            VStack(spacing: 6) {
                Text("暂无课程资料")
                    .font(.title3.bold())
                Text("导入课程 PDF 后，App 会复制文件、提取每页文字并建立按页索引。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            Button {
                isFileImporterPresented = true
            } label: {
                Label("导入 PDF", systemImage: "square.and.arrow.down")
            }
            .buttonStyle(FilledActionButtonStyle())
            .padding(.top, 4)
        }
        .padding(.vertical, 24)
        .frame(maxWidth: .infinity)
        .appCard(padding: 20)
    }

    private var footerRow: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "info.circle")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.top, 1)
            Text("导入的 PDF 会复制到 App 沙盒，提取每页文字并建立按页索引；左滑资料可删除。")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 4)
    }

    // MARK: - 资料卡片

    @ViewBuilder
    private func materialRow(_ material: StudyMaterial) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            NavigationLink {
                PDFReaderView(
                    title: material.title,
                    fileURL: container.paths.materialFileURL(named: material.storedFileName),
                    initialPageCount: material.pageCount
                )
            } label: {
                HStack(spacing: 12) {
                    IconTile(
                        systemName: "doc.richtext.fill",
                        tint: statusTint(material.status),
                        size: 42
                    )

                    VStack(alignment: .leading, spacing: 6) {
                        Text(material.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .multilineTextAlignment(.leading)

                        HStack(spacing: 6) {
                            Text(material.pageCount > 0 ? "\(material.pageCount) 页" : "页数待解析")
                            Text("·")
                            Text(material.importedAt.formatted(date: .abbreviated, time: .omitted))
                                .lineLimit(1)
                            Spacer(minLength: 6)
                            statusBadge(material.status)
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }

                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
            }
            .buttonStyle(.plain)

            if material.status == .failed {
                Divider()
                Text(viewModel?.indexErrorMessage(for: material) ?? "未提取到可搜索文字，该 PDF 可能是扫描版或无法解析。")
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)

                Button {
                    guard let viewModel else { return }
                    let modelContext = modelContext
                    Task {
                        await viewModel.retryIndexing(for: material, context: modelContext)
                    }
                } label: {
                    Label("重试索引", systemImage: "arrow.clockwise")
                        .font(.footnote.weight(.semibold))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
        .appCard(padding: 14)
    }

    private func statusTint(_ status: MaterialIndexStatus) -> Color {
        switch status {
        case .ready:
            return AppTheme.accent
        case .pending, .indexing:
            return AppTheme.indigo
        case .failed:
            return .red
        }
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
                Text("整理中")
            }
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(AppTheme.accent.opacity(0.12), in: Capsule())
            .foregroundStyle(AppTheme.accent)
        case .ready:
            statusLabel("可检索", systemImage: "checkmark.circle.fill", color: AppTheme.teal)
        case .failed:
            statusLabel("索引失败", systemImage: "exclamationmark.triangle.fill", color: .red)
        }
    }

    private func statusLabel(_ title: String, systemImage: String, color: Color) -> some View {
        Label(title, systemImage: systemImage)
            .font(.caption2.weight(.semibold))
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

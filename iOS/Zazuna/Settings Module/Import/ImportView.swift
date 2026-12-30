//
//  ImportView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

struct ImportView: View {
    @State private var vm = ImportViewModel()
    @State private var photos: [PhotosPickerItem] = []
    
    var body: some View {
        ZStack { step }
            .navigationTitle(vm.title)
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom) { actionBar }
            .onDisappear { vm.startOverIfSaved() }
            .onChange(of: vm.session.phase) { _, phase in
                if phase == .review {
                    vm.reviewReady()
                }
            }
            .onChange(of: vm.isNothingToRead) { _, isNothing in
                if isNothing {
                    vm.nothingFound()
                }
            }
            .fileImporter(isPresented: $vm.isShowingFiles, allowedContentTypes: vm.fileTypes, allowsMultipleSelection: true) { result in
                vm.filesPicked(result)
            }
            .photosPicker(isPresented: $vm.isShowingPhotos, selection: $photos, maxSelectionCount: vm.maxPhotos, matching: .images)
            .onChange(of: photos) { loadPhotos() }
            .alert(vm.confirmTitle, isPresented: Bindable(vm.session).isShowingConfirm) {
                Button(vm.confirmAction) { vm.session.confirm() }
                Button(vm.titles.cancel, role: .cancel) {}
            } message: {
                Text(vm.confirmMessage)
            }
            .alert(vm.deleteTitle, isPresented: $vm.isShowingDelete, presenting: vm.recordToDelete) { record in
                Button(vm.deleteAction, role: .destructive) { vm.delete(record) }
                Button(vm.titles.cancel, role: .cancel) {}
            } message: { record in
                Text(vm.deleteMessage(record))
            }
            .alert(vm.errorTitle, isPresented: $vm.isShowingError) {
                Button(vm.titles.ok, role: .cancel) {}
            } message: {
                Text(vm.session.saveError ?? "")
            }
            .sheet(item: $vm.openDraft, onDismiss: { vm.formClosed() }) { form(for: $0) }
            .aiAlerts(vm.session.runner)
            .protectsChanges(vm.hasChanges)
    }
}

// MARK: - Builder
extension ImportView {
    @ViewBuilder
    private var step: some View {
        switch vm.session.phase {
        case .basket: basket
        case .reading: reading
        case .review: ImportReviewList(vm: vm)
        case .saved(let record): saved(record)
        }
    }
    
    private var basket: some View {
        List {
            IntroSection(image: Image.system.importData, message: vm.introText)
            
            if !vm.session.files.isEmpty {
                Section {
                    CardRows(items: vm.session.files) { file in
                        fileRow(file)
                    }
                }
            }
            
            if !vm.session.rejected.isEmpty || vm.session.isPreparing {
                Section {
                    ForEach(vm.session.rejected) { file in
                        rejectedRow(file)
                    }
                    if vm.session.isPreparing {
                        progressRow(vm.preparingTitle) { vm.session.cancelPreparing() }
                    }
                }
                .listRowBackground(Color.zazuna.groupBackground)
            }
            
            Section {
                Button(action: { vm.isShowingFiles = true }) {
                    SettingsRow(title: vm.chooseFilesTitle, image: Image.system.importData)
                }
                .disabled(!vm.canAddFiles)
                
                Button(action: { vm.isShowingPhotos = true }) {
                    SettingsRow(title: vm.chooseScreenshotsTitle, image: Image.system.photos)
                }
                .disabled(!vm.canAddFiles)
            } footer: {
                FormHint(text: vm.basketHint)
            }
            .listRowBackground(Color.zazuna.groupBackground)
            
            if vm.session.runner.isReading {
                Section {
                    progressRow(vm.session.runner.readingTitle) { vm.session.runner.cancel() }
                }
                .listRowBackground(Color.zazuna.groupBackground)
            }
            
            if !vm.history.isEmpty {
                Section {
                    CardRows(items: vm.history) { record in
                        historyRow(record)
                    }
                } header: {
                    SectionTitle(title: vm.historyTitle, isSecondary: true)
                }
            }
        }
        .listScreenStyle()
    }
    
    private var reading: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: Metrics.spaceS) {
                    Text(vm.readingTitle)
                        .foregroundStyle(Color.zazuna.mainText)
                    ProgressView(value: vm.readingProgress)
                        .tint(Color.zazuna.accent)
                    if let found = vm.foundTitle {
                        Text(found)
                            .font(.subheadline)
                            .foregroundStyle(Color.zazuna.secondaryText)
                    }
                }
                .padding(.vertical, Metrics.spaceS)
                .accessibilityElement(children: .combine)
            } footer: {
                FormHint(text: vm.readingHint)
            }
            .listRowBackground(Color.zazuna.groupBackground)
        }
        .listScreenStyle()
    }
    
    private func saved(_ record: ImportRecord) -> some View {
        List {
            Section {
                VStack(spacing: Metrics.spaceS) {
                    Image.system.paid
                        .font(.largeTitle)
                        .foregroundStyle(Color.zazuna.accent)
                        .accessibilityHidden(true)
                    Text(vm.savedTitle(record))
                        .font(.headline)
                        .foregroundStyle(Color.zazuna.mainText)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, Metrics.spaceM)
            }
            .listRowBackground(Color.zazuna.groupBackground)
            
            DeleteSection(title: vm.deleteAction) { vm.askDelete(record) }
                .disabled(vm.isDeleting)
                .opacity(vm.isDeleting ? Metrics.disabledOpacity : 1)
        }
        .listScreenStyle()
    }
    
    private func fileRow(_ file: ImportFile) -> some View {
        HStack(spacing: Metrics.iconSpacing) {
            IconSlot { image(for: file.kind).foregroundStyle(Color.zazuna.accent) }
                .accessibilityHidden(true)
            RowTitles(title: file.name, subtitle: vm.subtitle(of: file), subtitleColor: vm.isNothing(file) ? Color.zazuna.warning : Color.zazuna.secondaryText)
            Spacer(minLength: 0)
        }
        .padding(.vertical, Metrics.spaceXS)
        .accessibilityElement(children: .combine)
        .swipeActions {
            if !vm.session.isLocked {
                DeleteButton(title: vm.removeTitle, role: .destructive, action: { vm.remove(file) })
                    .tint(Color.zazuna.destructive)
            }
        }
    }
    
    private func rejectedRow(_ file: ImportRejectedFile) -> some View {
        HStack(spacing: Metrics.iconSpacing) {
            RowTitles(title: file.name, subtitle: vm.message(of: file.error), subtitleColor: Color.zazuna.warning)
            Spacer(minLength: 0)
            Button(action: { vm.session.dismissRejected(file) }) {
                IconLabel(title: vm.removeTitle, image: Image.system.close)
                    .labelStyle(.iconOnly)
                    .frame(width: Metrics.hitTarget, height: Metrics.hitTarget)
                    .contentShape(.rect)
            }
            .buttonStyle(.borderless)
        }
        .padding(.vertical, Metrics.spaceXS)
    }
    
    private func historyRow(_ record: ImportRecord) -> some View {
        RowTitles(title: vm.recordTitle(record), subtitle: vm.recordSubtitle(record))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, Metrics.spaceXS)
            .accessibilityElement(children: .combine)
            .swipeActions {
                DeleteButton(title: vm.deleteAction, action: { vm.askDelete(record) })
                    .tint(Color.zazuna.destructive)
                    .disabled(vm.isDeleting)
            }
            .contextMenu {
                DeleteButton(title: vm.deleteAction, role: .destructive, action: { vm.askDelete(record) })
                    .disabled(vm.isDeleting)
            }
    }
    
    private func progressRow(_ title: String, cancel: (() -> Void)? = nil) -> some View {
        HStack(spacing: Metrics.iconSpacing) {
            ProgressView()
            Text(title)
                .foregroundStyle(Color.zazuna.secondaryText)
            Spacer(minLength: 0)
            if let cancel {
                Button(vm.titles.cancel, action: cancel)
                    .buttonStyle(.borderless)
                    .frame(minHeight: Metrics.hitTarget)
                    .contentShape(.rect)
            }
        }
        .rowHeight(.field)
        .accessibilityElement(children: .combine)
    }
    
    private func image(for kind: ImportFile.Kind) -> Image {
        switch kind {
        case .table: Image.system.table
        case .pdf: Image.system.terms
        case .images: Image.system.photos
        case .text: Image.system.purpose
        }
    }
    
    @ViewBuilder
    private var actionBar: some View {
        switch vm.session.phase {
        case .basket:
            bar {
                barLabel(vm.startTitle) { vm.session.start() }
                    .prominentButtonStyle()
                    .disabled(!vm.session.canStart || vm.isUnavailable)
            }
        case .reading:
            bar {
                barLabel(vm.stopTitle) { vm.session.stopReading() }
                    .buttonStyle(.bordered)
            }
        case .review:
            bar {
                barLabel(vm.addTitle) { vm.save() }
                    .prominentButtonStyle()
                    .disabled(!vm.canSave)
            }
        case .saved:
            EmptyView()
        }
    }
    
    private func bar<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .buttonBorderShape(.capsule)
            .tint(Color.zazuna.accent)
            .padding(.horizontal)
            .padding(.vertical, Metrics.barInset)
            .background(.bar)
    }
    
    private func barLabel(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .fontWeight(.medium)
                .frame(maxWidth: .infinity, minHeight: Metrics.hitTarget)
        }
    }
    
    private func form(for draft: ImportDraft) -> some View {
        SheetStack {
            if let spend = draft.spend {
                SpendFormView(spend: spend, marks: draft.marks, allowsScan: false)
            } else if let payment = draft.payment {
                PaymentFormView(payment: payment, isNew: true, marks: draft.marks) { vm.openDraft = nil }
            }
        }
    }
}

// MARK: - Logic
extension ImportView {
    private func loadPhotos() {
        let items = photos
        guard !items.isEmpty else { return }
        photos = []
        vm.photosPicked(items.map { item in { try? await item.loadTransferable(type: Data.self) } })
    }
}

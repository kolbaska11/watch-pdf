import SwiftUI
import PDFKit
import UniformTypeIdentifiers
import CryptoKit

@main
struct WatchPDFApp: App {
    var body: some Scene {
        WindowGroup { Home().preferredColorScheme(.dark) }
    }
}

struct Document {
    let name: String
    let key: String
    let pdf: PDFDocument
    let data: Data
}

struct ShareBatch: Identifiable {
    let id = UUID()
    let files: [URL]
}

private let mint = Color(red: 0.66, green: 0.97, blue: 0.83)
private let lilac = Color(red: 0.80, green: 0.72, blue: 1)
private let inkColor = Color(red: 0.06, green: 0.055, blue: 0.10)

struct Home: View {
    @State private var doc: Document?
    @State private var picker = false
    @State private var problem: String?
    @State private var current = 0
    @State private var first = 1
    @State private var count = 1
    @State private var parts = 2
    @State private var showingExport = false
    @State private var busy = false
    @State private var batch: ShareBatch?

    var body: some View {
        NavigationStack {
            ZStack {
                LinearGradient(colors: [Color(red:0.18,green:0.13,blue:0.29), inkColor], startPoint: .topLeading, endPoint: .bottom).ignoresSafeArea()
                if let d = doc {
                    VStack(spacing: 14) {
                        PDFReader(document: d, current: $current).id(d.key)
                        HStack {
                            Button { current = max(0, current - 1) } label: { Image(systemName: "chevron.left").frame(width: 44, height: 44) }
                                .disabled(current == 0).accessibilityLabel("Предыдущая")
                            Spacer()
                            Text("\(current + 1) / \(d.pdf.pageCount)").monospacedDigit()
                            Spacer()
                            Button { current = min(d.pdf.pageCount - 1, current + 1) } label: { Image(systemName: "chevron.right").frame(width: 44, height: 44) }
                                .disabled(current + 1 >= d.pdf.pageCount).accessibilityLabel("Следующая")
                        }
                        Button {
                            first = min(d.pdf.pageCount, current + 1)
                            count = 1
                            showingExport = true
                        } label: {
                            Label("Для Apple Watch", systemImage: "applewatch").frame(maxWidth: .infinity)
                        }.buttonStyle(.borderedProminent).controlSize(.large).tint(mint).foregroundColor(inkColor)
                    }.padding(.horizontal).padding(.bottom, 8)
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 20) {
                            Image(systemName: "applewatch").font(.system(size: 60)).foregroundColor(mint).padding(.top, 28)
                            Text("Конспект\nна запястье").font(.largeTitle.bold())
                            Text("Читайте PDF на iPhone. Подготовьте для часов только нужные страницы.").foregroundColor(.secondary)
                            Button { picker = true } label: {
                                Label("Выбрать PDF", systemImage: "doc.badge.plus").frame(maxWidth: .infinity)
                            }.buttonStyle(.borderedProminent).controlSize(.large).foregroundColor(inkColor)
                            Text("До 25 МБ  ·  Обработка на iPhone").font(.footnote).foregroundColor(.secondary)
                            VStack(alignment: .leading, spacing: 14) {
                                Label("Как читать на часах", systemImage: "photo.on.rectangle").font(.headline).foregroundColor(mint)
                                Text("1. Выберите страницы и размер фрагментов.")
                                Text("2. Сохраните изображения в «Фото» и добавьте их в синхронизируемый альбом.")
                                Text("3. Проверьте альбом в Watch → Мои часы → Фото. После синхронизации откройте «Фото» на часах.")
                            }.padding(20).frame(maxWidth: .infinity, alignment: .leading).background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 24))
                        }.padding(22)
                    }
                }
            }
            .navigationTitle(doc?.name ?? "Watch PDF")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if doc != nil {
                    ToolbarItem(placement: .navigationBarLeading) {
                        Button { doc = nil } label: { Image(systemName: "chevron.left") }.accessibilityLabel("Закрыть PDF")
                    }
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button { picker = true } label: { Image(systemName: "folder") }.accessibilityLabel("Другой PDF")
                    }
                }
            }
        }
        .tint(lilac)
        .fileImporter(isPresented: $picker, allowedContentTypes: [.pdf]) { result in
            do { open(try result.get()) } catch { problem = "Не удалось выбрать файл." }
        }
        .onOpenURL { url in if url.isFileURL && !busy && !showingExport && batch == nil { open(url) } }
        .alert("Watch PDF", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
            Button("Понятно") { problem = nil }
        } message: { Text(problem ?? "") }
        .sheet(isPresented: $showingExport) {
            if let d = doc {
                NavigationStack {
                    Form {
                        Section("До 10 страниц за раз") {
                            Stepper("Начать со страницы \(first)", value: $first, in: 1...d.pdf.pageCount)
                                .onChange(of: first) { new in count = min(count, d.pdf.pageCount - new + 1) }
                            Stepper("Страниц подряд — \(count)", value: $count, in: 1...max(1,min(10,d.pdf.pageCount-first+1)))
                        }
                        Section("Разделить каждую страницу") {
                            Picker("Части", selection: $parts) {
                                Text("Целиком").tag(1)
                                Text("На две").tag(2)
                                Text("На три").tag(3)
                            }.pickerStyle(.segmented)
                            Text("Фрагменты немного перекрываются. Номер страницы и части будет внизу.").font(.footnote).foregroundColor(.secondary)
                        }
                        Section {
                            if busy { ProgressView("Подготовка…") }
                            else {
                                Button("Поделиться · снимков \(count * parts)") { export(d) }
                            }
                            Text("В меню отправки выберите сохранение изображений. Учитывайте настройки iCloud для ваших фотографий.").font(.footnote)
                        }
                    }.disabled(busy)
                    .navigationTitle("Снимки для часов")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Закрыть") { showingExport = false }.disabled(busy) } }
                }.interactiveDismissDisabled(busy)
                .sheet(item: $batch) { set in ShareSheet(files: set.files) }
            }
        }
    }

    private func open(_ url: URL) {
        let scope = url.startAccessingSecurityScopedResource()
        defer { if scope { url.stopAccessingSecurityScopedResource() } }
        do {
            let limit = 25 * 1024 * 1024
            let values = try url.resourceValues(forKeys: [.fileSizeKey,.isRegularFileKey])
            guard values.isRegularFile == true else { problem = "Выберите файл PDF."; return }
            guard (values.fileSize ?? 0) <= limit else { problem = "Файл больше 25 МБ."; return }
            let handle = try FileHandle(forReadingFrom: url)
            defer { try? handle.close() }
            var data = Data()
            while let chunk = try handle.read(upToCount: 256*1024), !chunk.isEmpty {
                data.append(chunk)
                guard data.count <= limit else { problem = "Файл больше 25 МБ."; return }
            }
            guard let pdf = PDFDocument(data: data) else { problem = "Не удалось прочитать PDF."; return }
            guard !pdf.isLocked else { problem = "Нужна копия без пароля."; return }
            guard pdf.pageCount > 0 else { problem = "Нет страниц для чтения."; return }
            let key = "page." + SHA256.hash(data: data).map { String(format: "%02x",$0) }.joined()
            current = min(max(0,UserDefaults.standard.integer(forKey: key)),pdf.pageCount-1)
            doc = Document(name: url.deletingPathExtension().lastPathComponent, key: key, pdf: pdf, data: data)
        } catch { problem = "Не удалось открыть файл. Проверьте, что он доступен на iPhone." }
    }

    private func export(_ d: Document) {
        let data = d.data, start = first, total = count, split = parts
        busy = true
        Task {
            let result = await Task.detached(priority: .userInitiated) {
                makeImages(data, first: start, count: total, parts: split)
            }.value
            busy = false
            if let files = result { batch = ShareBatch(files: files) }
            else {
                showingExport = false
                try? await Task.sleep(nanoseconds: 400_000_000)
                problem = "Не удалось подготовить изображения. Проверьте разрешение на копирование и попробуйте одну страницу."
            }
        }
    }
}

private func makeImages(_ data: Data, first: Int, count: Int, parts: Int) -> [URL]? {
    guard let pdf = PDFDocument(data: data), pdf.allowsCopying, first >= 1, count > 0,
          first+count-1 <= pdf.pageCount, (1...3).contains(parts) else { return nil }
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    var files: [URL] = []
    do {
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        for number in first..<(first+count) {
            try autoreleasepool {
                guard let page = pdf.page(at: number-1) else { throw CocoaError(.fileReadCorruptFile) }
                let box = page.bounds(for: .cropBox)
                let rotated = page.rotation % 180 != 0
                let w = rotated ? box.height : box.width, h = rotated ? box.width : box.height
                guard w.isFinite, h.isFinite, w > 0, h > 0 else { throw CocoaError(.fileReadCorruptFile) }
                let scale = min(1280 / w, 3000 / h)
                guard scale.isFinite, scale > 0 else { throw CocoaError(.fileReadCorruptFile) }
                let format = UIGraphicsImageRendererFormat()
                format.scale = 1
                format.opaque = true
                let block = h * scale / CGFloat(parts)
                for i in 0..<parts {
                    try autoreleasepool {
                        let top = max(0, block * CGFloat(i) - 52)
                        let bottom = min(h * scale, block * CGFloat(i+1) + 52)
                        let size = CGSize(width: max(1,ceil(w*scale)), height: ceil(bottom-top)+56)
                        let jpg = UIGraphicsImageRenderer(size: size, format: format).jpegData(withCompressionQuality: 0.94) { renderer in
                            let ctx = renderer.cgContext
                            UIColor.white.setFill()
                            ctx.fill(CGRect(origin: .zero, size: size))
                            ctx.saveGState()
                            if let ref = page.pageRef {
                                ctx.translateBy(x: 0, y: h*scale-top)
                                ctx.scaleBy(x: 1, y: -1)
                                ctx.concatenate(ref.getDrawingTransform(.cropBox, rect: CGRect(x:0,y:0,width:w*scale,height:h*scale), rotate: 0, preserveAspectRatio: true))
                                ctx.drawPDFPage(ref)
                            } else {
                                ctx.translateBy(x: 0, y: h*scale-top)
                                ctx.scaleBy(x: scale, y: -scale)
                                page.draw(with: .cropBox, to: ctx)
                            }
                            ctx.restoreGState()
                            UIColor(red:0.16,green:0.10,blue:0.24,alpha:1).setFill()
                            ctx.fill(CGRect(x:0,y:size.height-56,width:size.width,height:56))
                            let title = "Стр. \(number)   ·   \(i+1) / \(parts)"
                            (title as NSString).draw(at: CGPoint(x:18,y:size.height-47), withAttributes: [.font:UIFont.boldSystemFont(ofSize:29),.foregroundColor:UIColor.white])
                        }
                        let url = dir.appendingPathComponent(String(format:"watch-%05d-%d.jpg",number,i+1))
                        try jpg.write(to:url,options:.atomic)
                        files.append(url)
                    }
                }
            }
        }
        return files
    } catch { try? FileManager.default.removeItem(at:dir);return nil }
}

struct PDFReader: UIViewRepresentable {
    let document: Document
    @Binding var current: Int
    func makeCoordinator() -> Observer { Observer(page: $current, key: document.key) }
    func makeUIView(context: Context) -> PDFView {
        let v = PDFView()
        v.backgroundColor = .clear
        v.displayMode = .singlePageContinuous
        v.displayDirection = .vertical
        v.document = document.pdf
        v.autoScales = true
        if let p = document.pdf.page(at:current) { v.go(to:p) }
        NotificationCenter.default.addObserver(context.coordinator,selector:#selector(Observer.changed(_:)),name:.PDFViewPageChanged,object:v)
        return v
    }
    func updateUIView(_ v: PDFView, context: Context) {
        guard let p = v.document?.page(at:current), p !== v.currentPage else { return }
        v.go(to:p)
        UserDefaults.standard.set(current,forKey:document.key)
    }
    final class Observer: NSObject {
        var page: Binding<Int>
        let key: String
        init(page: Binding<Int>,key: String) { self.page=page;self.key=key }
        @objc func changed(_ event: Notification) {
            guard let view = event.object as? PDFView, let p = view.currentPage, let document = view.document else { return }
            let index = document.index(for:p)
            guard index >= 0, index < document.pageCount else { return }
            if page.wrappedValue != index { page.wrappedValue = index }
            UserDefaults.standard.set(index,forKey:key)
        }
        deinit { NotificationCenter.default.removeObserver(self) }
    }
}

struct ShareSheet: UIViewControllerRepresentable {
    let files: [URL]
    func makeUIViewController(context:Context) -> UIActivityViewController {
        let vc = UIActivityViewController(activityItems:files,applicationActivities:nil)
        let dir = files.first?.deletingLastPathComponent()
        vc.completionWithItemsHandler = { _,_,_,_ in
            if let dir { try? FileManager.default.removeItem(at:dir) }
        }
        return vc
    }
    func updateUIViewController(_ vc:UIActivityViewController,context:Context) {}
}
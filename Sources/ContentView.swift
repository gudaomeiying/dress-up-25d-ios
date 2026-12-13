import SwiftUI
import PhotosUI

struct ClothingLayer: Identifiable {
    let id = UUID()
    var name: String
    var image: UIImage
    var offset: CGSize = .zero
    var scale: Double = 1
    var rotation: Double = 0 // degrees
}

struct ContentView: View {
    @State private var person: UIImage?
    @State private var layers: [ClothingLayer] = []
    @State private var selectedID: UUID?
    @State private var personItem: PhotosPickerItem?
    @State private var topItem: PhotosPickerItem?
    @State private var bottomItem: PhotosPickerItem?
    @State private var works: [URL] = LocalStore.listWorks()
    @State private var message: String?

    var body: some View {
        TabView {
            dressUpTab
                .tabItem { Label("换装", systemImage: "tshirt") }
            worksTab
                .tabItem { Label("作品墙", systemImage: "photo.on.rectangle.angled") }
        }
    }

    // MARK: - 换装页（游戏衣橱风）
    private var dressUpTab: some View {
        NavigationStack {
            VStack(spacing: 12) {
                canvas
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                controls
            }
            .padding()
            .background(LinearGradient(
                colors: [.pink.opacity(0.15), .purple.opacity(0.15)],
                startPoint: .top, endPoint: .bottom).ignoresSafeArea())
            .navigationTitle("换装衣橱")
            .alert("提示", isPresented: .constant(message != nil)) {
                Button("好") { message = nil }
            } message: { Text(message ?? "") }
        }
    }

    private var canvas: some View {
        GeometryReader { geo in
            ZStack {
                RoundedRectangle(cornerRadius: 20)
                    .fill(.white.opacity(0.7))
                if let person {
                    Image(uiImage: person)
                        .resizable().scaledToFit()
                        .padding(12)
                } else {
                    VStack(spacing: 8) {
                        Image(systemName: "person.crop.rectangle")
                            .font(.largeTitle)
                        Text("先上传人物照片\n全身或半身都可以")
                            .multilineTextAlignment(.center)
                    }
                    .foregroundStyle(.secondary)
                }
                ForEach($layers) { $layer in
                    Image(uiImage: layer.image)
                        .resizable().scaledToFit()
                        .frame(width: geo.size.width * 0.55 * CGFloat(layer.scale))
                        .rotationEffect(.degrees(layer.rotation))
                        .offset(layer.offset)
                        .shadow(color: .black.opacity(0.25), radius: 6, y: 4) // 伪 3D 层次
                        .overlay {
                            if selectedID == layer.id {
                                RoundedRectangle(cornerRadius: 8)
                                    .stroke(.pink, style: StrokeStyle(lineWidth: 2, dash: [6]))
                            }
                        }
                        .gesture(
                            DragGesture()
                                .onChanged { value in
                                    selectedID = layer.id
                                    layer.offset = value.translation
                                }
                        )
                        .onTapGesture { selectedID = layer.id }
                }
            }
        }
    }

    private var controls: some View {
        VStack(spacing: 10) {
            HStack {
                PhotosPicker(selection: $personItem, matching: .images) {
                    Label("人物照", systemImage: "person")
                }
                PhotosPicker(selection: $topItem, matching: .images) {
                    Label("上衣", systemImage: "tshirt")
                }
                PhotosPicker(selection: $bottomItem, matching: .images) {
                    Label("下装", systemImage: "figure.stand")
                }
            }
            .buttonStyle(.borderedProminent)

            if let idx = layers.firstIndex(where: { $0.id == selectedID }) {
                HStack {
                    Text("大小")
                    Slider(value: $layers[idx].scale, in: 0.4...1.8)
                }
                HStack {
                    Text("旋转")
                    Slider(value: $layers[idx].rotation, in: -45...45)
                }
            }

            HStack {
                Button("清空服装") { layers = []; selectedID = nil }
                    .buttonStyle(.bordered)
                Button("保存到作品墙") { saveWork() }
                    .buttonStyle(.borderedProminent)
                    .disabled(person == nil)
            }
            Text("照片只保存在本机，不上传云端")
                .font(.footnote).foregroundStyle(.secondary)
        }
        .onChange(of: personItem) { _, item in load(item) { person = CutoutService.personCutout($0) } }
        .onChange(of: topItem) { _, item in
            load(item) { addLayer(name: "上衣", image: CutoutService.clothingCutout($0), y: -60) }
        }
        .onChange(of: bottomItem) { _, item in
            load(item) { addLayer(name: "下装", image: CutoutService.clothingCutout($0), y: 80) }
        }
    }

    private func addLayer(name: String, image: UIImage, y: CGFloat) {
        let layer = ClothingLayer(name: name, image: image, offset: CGSize(width: 0, height: y))
        layers.append(layer)
        selectedID = layer.id
    }

    private func load(_ item: PhotosPickerItem?, apply: @escaping (UIImage) -> Void) {
        guard let item else { return }
        Task {
            if let data = try? await item.loadTransferable(type: Data.self),
               let image = UIImage(data: data) {
                await MainActor.run { apply(image) }
            }
        }
    }

    @MainActor
    private func saveWork() {
        let renderer = ImageRenderer(content: canvas.frame(width: 390, height: 560))
        renderer.scale = 3
        guard let image = renderer.uiImage, LocalStore.saveWork(image) != nil else {
            message = "保存失败，再试一次"
            return
        }
        works = LocalStore.listWorks()
        message = "已保存到作品墙"
    }

    // MARK: - 作品墙
    private var worksTab: some View {
        NavigationStack {
            ScrollView {
                if works.isEmpty {
                    Text("还没有作品，去换装页做第一套吧")
                        .foregroundStyle(.secondary)
                        .padding(.top, 60)
                }
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                    ForEach(works, id: \.self) { url in
                        if let image = UIImage(contentsOfFile: url.path) {
                            VStack {
                                Image(uiImage: image)
                                    .resizable().scaledToFit()
                                    .clipShape(RoundedRectangle(cornerRadius: 12))
                                ShareLink(item: url,
                                          preview: SharePreview("我的换装作品", image: Image(uiImage: image))) {
                                    Label("导出分享图", systemImage: "square.and.arrow.up")
                                        .font(.footnote)
                                }
                            }
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("作品墙")
            .onAppear { works = LocalStore.listWorks() }
        }
    }
}

import SwiftUI
import UIKit

struct PreviewDetailView: View {
    let image: UIImage
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack(alignment: .topTrailing) {
            AppBackground()

            ZoomableImageView(image: image)
                .padding(.top, 54)
                .ignoresSafeArea(edges: .bottom)

            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.headline.weight(.bold))
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .controlSize(.large)
            .padding(.top, 8)
            .padding(.trailing, 16)
            .accessibilityLabel("关闭预览")
        }
    }
}

struct ZoomableImageView: UIViewRepresentable {
    let image: UIImage

    func makeUIView(context: Context) -> ZoomContainerView {
        ZoomContainerView(image: image)
    }

    func updateUIView(_ uiView: ZoomContainerView, context: Context) {}
}

final class ZoomContainerView: UIView, UIScrollViewDelegate {
    private let scrollView = UIScrollView()
    private let imageView = UIImageView()
    private var hasConfiguredFrame = false

    init(image: UIImage) {
        super.init(frame: .zero)
        backgroundColor = .clear
        scrollView.delegate = self
        scrollView.minimumZoomLevel = 1
        scrollView.maximumZoomLevel = 8
        scrollView.bouncesZoom = true
        scrollView.showsVerticalScrollIndicator = true
        scrollView.showsHorizontalScrollIndicator = false
        scrollView.contentInsetAdjustmentBehavior = .never
        imageView.image = image
        imageView.contentMode = .scaleAspectFit
        imageView.isUserInteractionEnabled = true
        scrollView.addSubview(imageView)
        addSubview(scrollView)

        let doubleTap = UITapGestureRecognizer(target: self, action: #selector(handleDoubleTap(_:)))
        doubleTap.numberOfTapsRequired = 2
        scrollView.addGestureRecognizer(doubleTap)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        scrollView.frame = bounds
        guard !hasConfiguredFrame,
              bounds.width > 0,
              bounds.height > 0,
              let image = imageView.image,
              image.size.width > 0,
              image.size.height > 0 else {
            return
        }
        hasConfiguredFrame = true
        let fitWidth = bounds.width
        let fitHeight = fitWidth * image.size.height / image.size.width
        imageView.frame = CGRect(x: 0, y: 0, width: fitWidth, height: fitHeight)
        scrollView.contentSize = CGSize(width: fitWidth, height: fitHeight)
        scrollView.zoomScale = 1
    }

    func viewForZooming(in scrollView: UIScrollView) -> UIView? {
        imageView
    }

    @objc private func handleDoubleTap(_ recognizer: UITapGestureRecognizer) {
        if scrollView.zoomScale > 1.01 {
            scrollView.setZoomScale(1, animated: true)
        } else {
            let point = recognizer.location(in: imageView)
            let size = CGSize(width: bounds.width / 2.5, height: bounds.height / 2.5)
            let rect = CGRect(
                x: point.x - size.width / 2,
                y: point.y - size.height / 2,
                width: size.width,
                height: size.height
            )
            scrollView.zoom(to: rect, animated: true)
        }
    }
}

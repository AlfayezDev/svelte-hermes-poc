import UIKit

// This class is now optional since HermesRuntime handles most of the rendering
// Keeping it for potential future use or if you want to separate concerns

class ElementFactory {
    
    func createView(for kind: String) -> UIView {
        switch kind {
        case "view":
            return UIView()
        case "text":
            return UILabel()
        case "image":
            return UIImageView()
        case "input":
            let textField = UITextField()
            textField.borderStyle = .roundedRect
            return textField
        case "scroll-view":
            return UIScrollView()
        case "button":
            let button = UIView()
            button.backgroundColor = .systemRed
            button.layer.cornerRadius = 8
            return button
        default:
            return UIView()
        }
    }
    
    func applyBasicStyling(to view: UIView, kind: String) {
        switch kind {
        case "text":
            if let label = view as? UILabel {
                label.numberOfLines = 0
            }
        case "image":
            if let imageView = view as? UIImageView {
                imageView.contentMode = .scaleAspectFit
            }
        case "input":
            if let textField = view as? UITextField {
                textField.borderStyle = .roundedRect
            }
        default:
            break
        }
    }
}

// Legacy ElementNode class - keeping for reference but not used in new architecture
class ElementNode {
    let id: String
    let kind: String
    let view: UIView
    var children: [ElementNode] = []
    weak var parent: ElementNode?
    var attributes: [String: Any] = [:]
    
    init(id: String, kind: String, view: UIView) {
        self.id = id
        self.kind = kind
        self.view = view
    }
    
    func setAttribute(key: String, value: Any) {
        attributes[key] = value
        
        switch key {
        case "class":
            applyClass(value as? String ?? "")
        case "src":
            if let imageView = view as? UIImageView, let url = value as? String {
                loadImage(url: url, into: imageView)
            }
        case "text":
            if let label = view as? UILabel {
                label.text = value as? String
            }
        default:
            break
        }
    }
    
    private func applyClass(_ className: String) {
        switch className {
        case "main":
            view.backgroundColor = .white
        case "title":
            if let label = view as? UILabel {
                label.font = .boldSystemFont(ofSize: 24)
            }
        case "button":
            view.backgroundColor = .systemBlue
            view.layer.cornerRadius = 8
        default:
            break
        }
    }
    
    private func loadImage(url: String, into imageView: UIImageView) {
        guard let imageUrl = URL(string: url) else { return }
        
        URLSession.shared.dataTask(with: imageUrl) { data, _, _ in
            guard let data = data, let image = UIImage(data: data) else { return }
            DispatchQueue.main.async {
                imageView.image = image
            }
        }.resume()
    }
    
    func insertBefore(child: ElementNode, anchor: ElementNode?) {
        child.parent = self
        if let anchor = anchor, let index = children.firstIndex(where: { $0 === anchor }) {
            children.insert(child, at: index)
            view.insertSubview(child.view, at: index)
        } else {
            children.append(child)
            view.addSubview(child.view)
        }
    }
    
    func removeChild(_ child: ElementNode) {
        child.view.removeFromSuperview()
        children.removeAll { $0 === child }
        child.parent = nil
    }
}

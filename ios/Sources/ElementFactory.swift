import UIKit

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
        // Basic styling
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

class ElementFactory {
    func createPage(id: String, index: Int) -> ElementNode {
        let view = UIView(frame: UIScreen.main.bounds)
        return ElementNode(id: id, kind: "page", view: view)
    }
    
    func createElement(type: String) -> ElementNode {
        let view: UIView
        switch type {
        case "view": view = UIView()
        case "text": view = UILabel()
        case "image": view = UIImageView()
        case "input": view = UITextField()
        case "scroll-view": view = UIScrollView()
        default: view = UIView()
        }
        return ElementNode(id: UUID().uuidString, kind: type, view: view)
    }
    
    func createTextNode(text: String) -> ElementNode {
        let label = UILabel()
        label.text = text
        return ElementNode(id: UUID().uuidString, kind: "text", view: label)
    }
    
    func createComment() -> ElementNode {
        let view = UIView()
        view.isHidden = true
        return ElementNode(id: UUID().uuidString, kind: "comment", view: view)
    }
}

import AppKit

/// Layout a griglia che allarga le card per riempire ogni riga, senza buchi tra le colonne.
/// Si ricalcola ogni volta che cambia la larghezza (ridimensionamento, schermo intero).
final class AdaptiveGridLayout: NSCollectionViewFlowLayout {
    override init() {
        super.init()
        let w = GameCardItem.minWidth
        itemSize = NSSize(width: w, height: GameCardItem.height(forWidth: w))
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) non supportato") }

    override func prepare() {
        if let cv = collectionView {
            let width = cv.enclosingScrollView?.contentSize.width ?? cv.bounds.width
            let size = AdaptiveGridLayout.itemSize(forAvailable: width - sectionInset.left - sectionInset.right - 24,
                                                   spacing: minimumInteritemSpacing)
            if size != itemSize { itemSize = size }
        }
        super.prepare()
    }

    override func shouldInvalidateLayout(forBoundsChange newBounds: NSRect) -> Bool {
        guard let cv = collectionView else { return true }
        return newBounds.width != cv.bounds.width || super.shouldInvalidateLayout(forBoundsChange: newBounds)
    }

    static func itemSize(forAvailable available: CGFloat, spacing: CGFloat) -> NSSize {
        let minW = GameCardItem.minWidth, maxW = GameCardItem.maxWidth
        guard available > minW else { return NSSize(width: minW, height: GameCardItem.height(forWidth: minW)) }
        var columns = max(1, Int((available + spacing) / (minW + spacing)))
        var width = (available - spacing * CGFloat(columns - 1)) / CGFloat(columns)
        let wider = (available - spacing * CGFloat(columns)) / CGFloat(columns + 1)
        if width > maxW && wider >= minW { columns += 1; width = wider }
        width = floor(width)
        return NSSize(width: width, height: GameCardItem.height(forWidth: width))
    }
}

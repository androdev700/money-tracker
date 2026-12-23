/// The icons to choose from, and what else can be one.
nonisolated enum Icons {
    /// With the words people search for them by.
    static let suggested: [(emoji: String, words: String)] = [
        ("🍜", "food noodles meal eat"), ("🍕", "pizza food"), ("🍔", "burger food fast"), ("🍛", "curry rice biryani food"), ("🍱", "bento lunch tiffin"),
        ("🥗", "salad healthy food"), ("🍰", "cake dessert sweet"), ("☕", "coffee tea cafe"), ("🍩", "donut snack sweet"),
        ("🥡", "takeaway delivery food"), ("🛒", "groceries cart shopping supermarket"), ("🥦", "vegetables groceries veggies"),
        ("🍎", "fruit apple groceries"), ("🥛", "milk dairy groceries"), ("🧺", "basket laundry groceries"), ("🏠", "home house rent"),
        ("🏡", "house garden home family"), ("🛋️", "furniture sofa home"), ("🧹", "cleaning broom home maid"), ("🔌", "electricity power plug bill"),
        ("💡", "electricity bulb light utilities idea"), ("🪴", "plant garden home"), ("🛠️", "tools repair maintenance"), ("🔑", "key rent deposit"),
        ("👨‍👩‍👧", "family parents kids"), ("👨‍👩‍👧‍👦", "family parents children"), ("👪", "family"), ("👶", "baby kids child"),
        ("👵", "grandma parents elders"), ("👴", "grandpa parents elders"), ("💑", "couple partner date love"), ("❤️", "love heart partner"),
        ("🎁", "gift present birthday"), ("🎂", "birthday cake party"), ("🚗", "car vehicle"), ("🏍️", "motorcycle bike vehicle"),
        ("🛵", "scooter bike vehicle"), ("⛽", "fuel petrol gas"), ("🚕", "taxi cab uber ola"), ("✈️", "flight travel plane trip"),
        ("🚆", "train travel railway"), ("🚌", "bus travel commute"), ("🅿️", "parking"), ("🧳", "travel luggage trip holiday"),
        ("🏨", "hotel stay travel"), ("🗺️", "trip travel map holiday"), ("💊", "health medicine pharmacy"), ("🏥", "hospital health doctor"),
        ("🩺", "doctor health checkup"), ("🦷", "dentist teeth health"), ("💪", "gym fitness workout"), ("🧘", "yoga wellness fitness"),
        ("🛍️", "shopping bags"), ("👕", "clothes tshirt shopping"), ("👟", "shoes sneakers"), ("👗", "dress clothes fashion"),
        ("📱", "phone mobile recharge"), ("💻", "laptop computer electronics"), ("🎧", "headphones music electronics"), ("⌚", "watch accessories"),
        ("👤", "personal self me"), ("💇", "haircut salon grooming"), ("💅", "beauty nails salon"), ("🧴", "skincare toiletries personal care"),
        ("📚", "books reading education"), ("🎬", "movies cinema entertainment"), ("🎮", "games gaming entertainment"),
        ("🎵", "music subscription spotify"), ("🎟️", "tickets events entertainment"), ("📺", "tv streaming netflix subscription"),
        ("🍺", "beer drinks bar"), ("🍷", "wine drinks"), ("🍸", "cocktail drinks party"), ("🥂", "celebration drinks party"),
        ("📶", "internet wifi broadband bill"), ("🧾", "bills receipt invoice"), ("💳", "card credit payment"), ("🏦", "bank emi loan"),
        ("💰", "money savings cash"), ("📈", "investment stocks savings"), ("🛡️", "insurance protection"), ("💧", "water bill utilities"),
        ("🔥", "gas cooking utilities"), ("⚡", "electricity power utilities"), ("🎓", "education school college fees"), ("✏️", "stationery school"),
        ("🐶", "dog pet"), ("🐱", "cat pet"), ("🐾", "pets animals vet"), ("🙏", "donation charity religion temple"), ("🎉", "party celebration events"),
        ("📦", "delivery package misc"), ("✨", "misc other special"), ("🏷️", "misc tag other"),
    ]

    private static let filler: Set<Substring> = ["with", "and", "of", "the", "a", "for", "face"]

    /// Every word has to start one of the icon's words. Also reads names like ":house_with_garden:".
    static func matching(_ text: String) -> [(emoji: String, words: String)] {
        let terms = text.lowercased().split { $0.isWhitespace || ":_-".contains($0) }.filter { !filler.contains($0) }
        return suggested.filter { icon in terms.allSatisfy { term in icon.words.split(separator: " ").contains { $0.hasPrefix(term) } } }
    }

    /// The last emoji in `text`. A joined one, such as a family, is one character.
    static func emoji(in text: String) -> String? { text.last(where: isEmoji).map(String.init) }

    /// The server's limit. Only couples with two skin tones are longer.
    static func isTooLong(_ emoji: String) -> Bool { emoji.unicodeScalars.count > 8 }

    private static func isEmoji(_ character: Character) -> Bool {
        guard let first = character.unicodeScalars.first, first.properties.isEmoji else { return false }
        // Digits, # and * count as emoji too, but only look like one when something follows them.
        return first.value > 0xFF || character.unicodeScalars.count > 1
    }
}

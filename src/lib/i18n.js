import { createContext, createElement, useCallback, useContext, useEffect, useState } from "react";

const LOCALE_KEY = "seekin_storefront_locale";

export const SUPPORTED_LOCALES = [
  { code: "en", label: "English", short: "EN" },
  { code: "hi", label: "हिन्दी", short: "हिं" },
  { code: "kn", label: "ಕನ್ನಡ", short: "ಕನ್ನಡ" },
];

const DICTIONARY = {
  en: {
    brandTagline: "Best or Nothing",
    shop: "Shop All",
    men: "Men",
    women: "Women",
    kids: "Kids",
    accessories: "Accessories",
    offers: "Offers",
    b2b: "Wholesale B2B",
    searchPlaceholder: "Search sneakers, t-shirts, brands...",
    wishlist: "Wishlist",
    bag: "Bag",
    account: "Account",
    signIn: "Sign In",
    trackOrder: "Track Order",
    help: "Help & Policies",
    newArrivals: "New Arrivals",
    bestsellers: "Bestsellers",
    shopByDept: "Shop by Department",
    shopByBrand: "Featured Brands",
    editorialStories: "Policies & Stories",
    viewAll: "View all",
    addToBag: "Add to Bag",
    buyNow: "Buy Now",
    selectSize: "Select Size",
    outOfStock: "Out of stock",
    inStock: "In stock",
    checkPin: "Check PIN Delivery",
    checkout: "Proceed to Checkout",
    continueShopping: "Continue Shopping",
    filters: "Filters",
    clearAll: "Clear all",
    noProducts: "No products matched your filters.",
    demoBadge: "ACADEMIC DEMO",
    reviews: "Customer Reviews",
    sizeGuide: "Size Guide",
    emptyBag: "Your bag is empty",
    emptyWishlist: "Your wishlist is empty",
  },
  hi: {
    brandTagline: "बेस्ट ऑर नथिंग",
    shop: "सभी उत्पाद",
    men: "पुरुष",
    women: "महिलाएं",
    kids: "बच्चे",
    accessories: "एक्सेसरीज़",
    offers: "ऑफ़र्स",
    b2b: "थोक B2B",
    searchPlaceholder: "स्नीकर्स, टी-शर्ट, ब्रांड खोजें...",
    wishlist: "विशलिस्ट",
    bag: "बैग",
    account: "खाता",
    signIn: "साइन इन",
    trackOrder: "ऑर्डर ट्रैक करें",
    help: "सहायता और नीतियां",
    newArrivals: "नए आगमन",
    bestsellers: "बेस्टसेलर",
    shopByDept: "विभाग के अनुसार खरीदें",
    shopByBrand: "प्रमुख ब्रांड",
    editorialStories: "नीतियां और कहानियां",
    viewAll: "सभी देखें",
    addToBag: "बैग में जोड़ें",
    buyNow: "अभी खरीदें",
    selectSize: "साइज़ चुनें",
    outOfStock: "स्टॉक में नहीं",
    inStock: "उपलब्ध",
    checkPin: "पिन कोड जांचें",
    checkout: "चेकआउट पर जाएं",
    continueShopping: "खरीदारी जारी रखें",
    filters: "फ़िल्टर",
    clearAll: "सभी साफ़ करें",
    noProducts: "आपके फ़िल्टर से कोई उत्पाद नहीं मिला।",
    demoBadge: "शैक्षणिक डेमो",
    reviews: "ग्राहक समीक्षाएं",
    sizeGuide: "साइज़ गाइड",
    emptyBag: "आपका बैग खाली है",
    emptyWishlist: "आपकी विशलिस्ट खाली है",
  },
  kn: {
    brandTagline: "ಬೆಸ್ಟ್ ಆರ್ ನಥಿಂಗ್",
    shop: "ಎಲ್ಲಾ ಉತ್ಪನ್ನಗಳು",
    men: "ಪುರುಷರು",
    women: "ಮಹಿಳೆಯರು",
    kids: "ಮಕ್ಕಳು",
    accessories: "ಪರಿಕರಗಳು",
    offers: "ಕೊಡುಗೆಗಳು",
    b2b: "ಸಗಟು B2B",
    searchPlaceholder: "ಸ್ನೀಕರ್ಸ್, ಟಿ-ಶರ್ಟ್, ಬ್ರಾಂಡ್ ಹುಡುಕಿ...",
    wishlist: "ಇಷ್ಟಪಟ್ಟಿ",
    bag: "ಬ್ಯಾಗ್",
    account: "ಖಾತೆ",
    signIn: "ಸೈನ್ ಇನ್",
    trackOrder: "ಆರ್ಡರ್ ಟ್ರ್ಯಾಕ್",
    help: "ಸಹಾಯ ಮತ್ತು ನೀತಿಗಳು",
    newArrivals: "ಹೊಸ ಉತ್ಪನ್ನಗಳು",
    bestsellers: "ಅತಿ ಹೆಚ್ಚು ಮಾರಾಟ",
    shopByDept: "ವಿಭಾಗದ ಪ್ರಕಾರ ಖರೀದಿಸಿ",
    shopByBrand: "ಪ್ರಮುಖ ಬ್ರಾಂಡ್‌ಗಳು",
    editorialStories: "ನೀತಿಗಳು ಮತ್ತು ಮಾಹಿತಿ",
    viewAll: "ಎಲ್ಲಾ ನೋಡಿ",
    addToBag: "ಬ್ಯಾಗ್‌ಗೆ ಸೇರಿಸಿ",
    buyNow: "ಈಗಲೇ ಖರೀದಿಸಿ",
    selectSize: "ಗಾತ್ರ ಆಯ್ಕೆಮಾಡಿ",
    outOfStock: "ಸ್ಟಾಕ್ ಇಲ್ಲ",
    inStock: "ಲಭ್ಯವಿದೆ",
    checkPin: "ಪಿನ್ ಕೋಡ್ ಪರಿಶೀಲಿಸಿ",
    checkout: "ಚೆಕ್‌ಔಟ್‌ಗೆ ಮುಂದುವರಿಯಿರಿ",
    continueShopping: "ಖರೀದಿ ಮುಂದುವರಿಸಿ",
    filters: "ಫಿಲ್ಟರ್‌ಗಳು",
    clearAll: "ಎಲ್ಲಾ ತೆರವುಗೊಳಿಸಿ",
    noProducts: "ನಿಮ್ಮ ಫಿಲ್ಟರ್‌ಗೆ ಯಾವುದೇ ಉತ್ಪನ್ನ ಸಿಗಲಿಲ್ಲ.",
    demoBadge: "ಶೈಕ್ಷಣಿಕ ಡೆಮೋ",
    reviews: "ಗ್ರಾಹಕರ ವಿಮರ್ಶೆಗಳು",
    sizeGuide: "ಗಾತ್ರ ಮಾರ್ಗದರ್ಶಿ",
    emptyBag: "ನಿಮ್ಮ ಬ್ಯಾಗ್ ಖಾಲಿ ಇದೆ",
    emptyWishlist: "ನಿಮ್ಮ ಇಷ್ಟಪಟ್ಟಿ ಖಾಲಿ ಇದೆ",
  },
};

const LocaleContext = createContext(null);

export function LocaleProvider({ children }) {
  const [locale, setLocaleState] = useState(() => {
    if (typeof window === "undefined") return "en";
    const saved = window.localStorage.getItem(LOCALE_KEY);
    return saved === "hi" || saved === "kn" ? saved : "en";
  });

  useEffect(() => {
    if (typeof document !== "undefined") {
      document.documentElement.lang = locale;
    }
    if (typeof window !== "undefined") {
      window.localStorage.setItem(LOCALE_KEY, locale);
    }
  }, [locale]);

  const setLocale = useCallback((next) => {
    setLocaleState(next === "hi" || next === "kn" ? next : "en");
  }, []);

  const t = useCallback(
    (key) => DICTIONARY[locale]?.[key] ?? DICTIONARY.en[key] ?? key,
    [locale]
  );

  return createElement(LocaleContext.Provider, { value: { locale, setLocale, t } }, children);
}

export function useLocale() {
  const ctx = useContext(LocaleContext);
  if (!ctx) throw new Error("useLocale must be used inside LocaleProvider");
  return ctx;
}

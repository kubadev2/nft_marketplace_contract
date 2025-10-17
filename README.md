# NFT Marketplace (Solidity)

Ten kontrakt implementuje **bezpieczny i zoptymalizowany pod kątem gazu** zdecentralizowany rynek (marketplace) typu "listing", umożliwiający użytkownikom wystawianie i kupowanie tokenów **ERC-721** (NFT) z wykorzystaniem natywnej waluty sieci (ETH/MATIC/CHZ).

Kontrakt jest zoptymalizowany pod kątem bezpieczeństwa i wydajności dzięki zastosowaniu modułu **ReentrancyGuard** oraz błędów niestandardowych (custom errors).

## 🚀 Kluczowe Cechy

* **Model Listing:** Użytkownicy wystawiają NFT, autoryzując kontrakt do zarządzania tokenem (poprzez `approve` lub `setApprovalForAll`).
* **Mechanizm Wyceny:** Ceny są przechowywane w **tokenach** (np. CHZ, gdzie 1 jednostka odpowiada 1 ether/wei), co zapewnia prostotę interfejsu przy zachowaniu precyzji cenowej na blockchainie (użycie `1 ether` do skalowania).
* **Zabezpieczenie przed Reentrancy:** Wszystkie funkcje modyfikujące stan (handel, anulowanie, wypłaty) są chronione za pomocą modyfikatora `nonReentrant`.
* **Automatyczny Zwrot Nadpłaty:** Wypłata do kupującego, jeśli przesłał więcej niż wymagana cena (`msg.value > priceWei`).
* **Opłata Transakcyjna (Fee):** Stała opłata w wysokości **2%** jest potrącana przy każdej transakcji i kierowana na adres `feeReceiver`.

## ⚙️ Wymagania Technologiczne i Struktura

### Dziedziczenie i Standardy

* **Kontrakt Bazowy:** Brak, ale implementuje funkcje wymagające standardu **IERC721**.
* **Moduły:** `ReentrancyGuard` (OpenZeppelin) dla zwiększenia bezpieczeństwa.
* **Wersja:** Solidity `^0.8.20`.

### Mechanizmy Prowizji

| Stała | Wartość | Opis |
| `feeReceiver` | `0xc04fc7eAfC0B8553b74568e26A8c515321645ca1` | Adres, na który trafiają wszystkie opłaty transakcyjne (2% od ceny). |
| `FEE_PERCENT` | `2` | Stała opłata transakcyjna (2%). |

## 🛠️ Funkcje Kontraktu (API)

### 1. Wystawianie (Listing)

`function listItem(address nftAddress, uint256 tokenId, uint256 priceTokens) external nonReentrant`

Wystawia token NFT za określoną cenę. Wymaga uprzedniej autoryzacji tokena ERC-721 na rzecz tego kontraktu.

* **Wymagania:** Wystawiający musi być właścicielem tokena i musi autoryzować kontrakt (poprzez `approve` lub `setApprovalForAll`).
* **Wycena:** Wartość `priceTokens` jest przeliczana na `priceWei` przez mnożenie przez `1 ether` (`priceTokens * 1 ether`).

### 2. Kupowanie

`function buyItem(address nftAddress, uint256 tokenId) external payable nonReentrant`

Kupuje wystawiony token. Transakcja musi zawierać **wartość równą lub wyższą niż cena wystawienia** (`msg.value >= item.priceWei`).

* **Przepływ Pieniądza:** Całkowita cena minus 2% opłaty trafia do sprzedawcy. Opłata trafia do kontraktu. Nadpłata (jeśli `msg.value > item.priceWei`) jest automatycznie zwracana kupującemu.
* **Transfer NFT:** Kontrakt wywołuje `safeTransferFrom` na rzecz kupującego.

### 3. Anulowanie i Wypłata Opłat (Admin/Właściciel)

`function cancelListing(address nftAddress, uint256 tokenId) external nonReentrant`
Umożliwia właścicielowi (sprzedawcy) usunięcie własnego listingu i odzyskanie tokena.

`function withdrawFees() external nonReentrant`
Pozwala adresowi `feeReceiver` (odbiorcy opłat) na wypłacenie wszystkich zgromadzonych w kontrakcie opłat.

## ⛔ Niestandardowe Błędy (Custom Errors)

Kontrakt używa niestandardowych błędów (tańszych pod względem kosztu gazu niż tradycyjne `require`), aby wskazać specyficzne problemy:

* `PriceZero()`: Cena wystawienia nie może wynosić 0.
* `NotOwner()`: Wystawiający/anulujący nie jest właścicielem tokena.
* `NotApproved()`: Kontrakt nie ma uprawnień do transferu tokena.
* `ListingNotFound()`: Próba kupna listingu, który nie istnieje.
* `PriceTooLow()`: Kupujący nie wysłał wystarczającej ilości Etheru.
* `EthTransferFailed()`: Niepowodzenie w wysłaniu Etheru do sprzedawcy lub zwrocie nadpłaty.
* `WithdrawZero()`: Brak zgromadzonych opłat do wypłaty.

## 🔔 Zdarzenia (Events)

Kontrakt emituje zdarzenia dla kluczowych operacji, co pozwala aplikacjom zewnętrznym i eksploratorom blockchain śledzić handel:

* `Listed`: Wystawienie nowego tokena.
* `Purchased`: Udany zakup tokena.
* `Cancelled`: Anulowanie listingu przez sprzedawcę.
* `FeesWithdrawn`: Wypłacenie zgromadzonych opłat przez `feeReceiver`.
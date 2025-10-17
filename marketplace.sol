// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import "@openzeppelin/contracts/token/ERC721/IERC721.sol";

/* ---------- CUSTOM ERRORS (tańsze niż require("...")) ---------- */
error PriceZero();
error NotOwner();
error NotApproved();
error ListingNotFound();
error PriceTooLow();
error EthTransferFailed();
error WithdrawZero();

contract NFTMarketplace is ReentrancyGuard {
    struct Listing {
        address seller;
        uint256 priceWei;     // zapis w wei wewnątrz
        uint256 priceTokens;  // “goła” wartość, 1 == 1 CHZ
    }

    mapping(address => mapping(uint256 => Listing)) public listings;

    address public constant feeReceiver =
        0xc04fc7eAfC0B8553b74568e26A8c515321645ca1;
    uint256 public constant FEE_PERCENT = 2;

    /* ---------- EVENTY ---------- */
    event Listed(
        address indexed seller,
        address indexed nft,
        uint256 indexed tokenId,
        uint256 priceTokens
    );
    event Purchased(
        address indexed buyer,
        address indexed nft,
        uint256 indexed tokenId,
        uint256 priceTokens
    );
    event Cancelled(
        address indexed seller,
        address indexed nft,
        uint256 indexed tokenId
    );
    event FeesWithdrawn(uint256 amountWei);

    /* ---------- LISTING ---------- */
    /// @notice Wystaw NFT za `priceTokens` (np. 1 == 1 CHZ)
    function listItem(
        address nftAddress,
        uint256 tokenId,
        uint256 priceTokens
    ) external nonReentrant {
        if (priceTokens == 0) revert PriceZero();

        IERC721 nft = IERC721(nftAddress);
        if (nft.ownerOf(tokenId) != msg.sender) revert NotOwner();

        if (
            nft.getApproved(tokenId) != address(this) &&
            !nft.isApprovedForAll(msg.sender, address(this))
        ) revert NotApproved();

        listings[nftAddress][tokenId] = Listing({
            seller: msg.sender,
            priceWei: priceTokens * 1 ether,
            priceTokens: priceTokens
        });

        emit Listed(msg.sender, nftAddress, tokenId, priceTokens);
    }

    /* ---------- BUY ---------- */
    /// @notice Kup NFT – **wysyłasz ≥ cenę**; nadpłata wraca automatycznie
    function buyItem(
        address nftAddress,
        uint256 tokenId
    ) external payable nonReentrant {
        Listing memory item = listings[nftAddress][tokenId];
        if (item.priceWei == 0) revert ListingNotFound();
        if (msg.value < item.priceWei) revert PriceTooLow();

        // *nie usuwaj* listingu jeśli transfer NFT się wywróci
        delete listings[nftAddress][tokenId];

        uint256 fee = (item.priceWei * FEE_PERCENT) / 100;
        uint256 sellerAmount = item.priceWei - fee;

        /* --- wypłata sprzedawcy --- */
        (bool okSeller, ) = item.seller.call{value: sellerAmount}("");
        if (!okSeller) revert EthTransferFailed();

        /* --- transfer NFT --- */
        IERC721(nftAddress).safeTransferFrom(
            item.seller,
            msg.sender,
            tokenId,
            ""
        );

        emit Purchased(msg.sender, nftAddress, tokenId, item.priceTokens);

        /* --- zwrot nadpłaty --- */
        uint256 refund = msg.value - item.priceWei;
        if (refund > 0) {
            (bool okRefund, ) = msg.sender.call{value: refund}("");
            if (!okRefund) revert EthTransferFailed();
        }
    }

    /* ---------- ADMIN ---------- */
    function cancelListing(address nftAddress, uint256 tokenId)
        external
        nonReentrant
    {
        Listing memory item = listings[nftAddress][tokenId];
        if (item.seller != msg.sender) revert NotOwner();

        delete listings[nftAddress][tokenId];
        emit Cancelled(msg.sender, nftAddress, tokenId);
    }

    function withdrawFees() external nonReentrant {
        if (msg.sender != feeReceiver) revert NotOwner();
        uint256 amount = address(this).balance;
        if (amount == 0) revert WithdrawZero();

        (bool ok, ) = feeReceiver.call{value: amount}("");
        if (!ok) revert EthTransferFailed();
        emit FeesWithdrawn(amount);
    }

    /* ---------- GETTERS ---------- */
    function getPriceTokens(address nft, uint256 id)
        external
        view
        returns (uint256)
    {
        return listings[nft][id].priceTokens;
    }

    function getPriceWei(address nft, uint256 id)
        external
        view
        returns (uint256)
    {
        return listings[nft][id].priceWei;
    }

    function marketplaceBalanceWei() external view returns (uint256) {
        return address(this).balance;
    }
}

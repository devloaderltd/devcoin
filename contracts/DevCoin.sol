// SPDX-License-Identifier: MIT
// Compatible with OpenZeppelin Contracts ^5.6.0
pragma solidity ^0.8.27;

import {OwnableUpgradeable} from "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";
import {ERC20Upgradeable} from "@openzeppelin/contracts-upgradeable/token/ERC20/ERC20Upgradeable.sol";
import {ERC1363Upgradeable} from "@openzeppelin/contracts-upgradeable/token/ERC20/extensions/ERC1363Upgradeable.sol";
import {ERC20BurnableUpgradeable} from "@openzeppelin/contracts-upgradeable/token/ERC20/extensions/ERC20BurnableUpgradeable.sol";
import {ERC20FlashMintUpgradeable} from "@openzeppelin/contracts-upgradeable/token/ERC20/extensions/ERC20FlashMintUpgradeable.sol";
import {ERC20PausableUpgradeable} from "@openzeppelin/contracts-upgradeable/token/ERC20/extensions/ERC20PausableUpgradeable.sol";
import {ERC20PermitUpgradeable} from "@openzeppelin/contracts-upgradeable/token/ERC20/extensions/ERC20PermitUpgradeable.sol";
import {ERC20VotesUpgradeable} from "@openzeppelin/contracts-upgradeable/token/ERC20/extensions/ERC20VotesUpgradeable.sol";
import {ERC20BridgeableUpgradeable} from "@openzeppelin/contracts-upgradeable/token/ERC20/extensions/draft-ERC20BridgeableUpgradeable.sol";
import {NoncesUpgradeable} from "@openzeppelin/contracts-upgradeable/utils/NoncesUpgradeable.sol";
import {Initializable} from "@openzeppelin/contracts/proxy/utils/Initializable.sol";

/// @custom:security-contact support@devloader.com
contract DevCoin is Initializable, ERC20Upgradeable, ERC20BridgeableUpgradeable, OwnableUpgradeable, ERC20BurnableUpgradeable, ERC20PausableUpgradeable, ERC1363Upgradeable, ERC20PermitUpgradeable, ERC20VotesUpgradeable, ERC20FlashMintUpgradeable {
    
    /// @custom:storage-location erc7201:DevCoin.DevCoin
    struct DevCoinStorage {
        address tokenBridge;
        address treasuryWallet;
        uint256 transferTaxRate; // e.g., 200 = 2%
        uint256 maxWalletAmount;
        mapping(address => bool) isExcludedFromFeesAndLimits;
    }

    // keccak256(abi.encode(uint256(keccak256("DevCoin.DevCoin")) - 1)) & ~bytes32(uint256(0xff))
    bytes32 private constant DEVCOIN_STORAGE_LOCATION = 0xcd8ab69045a759430e1caf900798658c256a17b2d84d346afb5028ccc01e3700;
    
    error Unauthorized();
    error ExceedsMaxWallet();

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    function initialize(
        address tokenBridge_, 
        address initialOwner, 
        address recipient,
        address treasuryWallet_,
        uint256 maxWalletAmount_
    ) public initializer {
        __ERC20_init("Dev Coin", "DVC");
        __ERC20Bridgeable_init();
        __Ownable_init(initialOwner);
        __ERC20Burnable_init();
        __ERC20Pausable_init();
        __ERC1363_init();
        __ERC20Permit_init("Dev Coin");
        __ERC20Votes_init();
        __ERC20FlashMint_init();

        require(tokenBridge_ != address(0), "Invalid tokenBridge_ address");
        require(treasuryWallet_ != address(0), "Invalid treasury address");

        DevCoinStorage storage $ = _getDevCoinStorage();
        $.tokenBridge = tokenBridge_;
        $.treasuryWallet = treasuryWallet_;
        $.transferTaxRate = 200; // Default 2% Tax (10000 = 100%)
        $.maxWalletAmount = maxWalletAmount_;

        // Exclude critical addresses from taxes and limits
        $.isExcludedFromFeesAndLimits[initialOwner] = true;
        $.isExcludedFromFeesAndLimits[recipient] = true;
        $.isExcludedFromFeesAndLimits[tokenBridge_] = true;
        $.isExcludedFromFeesAndLimits[address(this)] = true;

        if (block.chainid == 11155111) {
            _mint(recipient, 1000000000000 * 10 ** decimals());
        }
    }

    function _checkTokenBridge(address caller) internal view override {
        DevCoinStorage storage $ = _getDevCoinStorage();
        if (caller != $.tokenBridge) revert Unauthorized();
    }

    function _getDevCoinStorage() private pure returns (DevCoinStorage storage $) {
        assembly { $.slot := DEVCOIN_STORAGE_LOCATION }
    }

    // --- Admin Configuration ---

    function setTokenBridge(address tokenBridge_) public onlyOwner {
        require(tokenBridge_ != address(0), "Invalid tokenBridge_ address");
        DevCoinStorage storage $ = _getDevCoinStorage();
        $.tokenBridge = tokenBridge_;
    }

    function setTaxRate(uint256 newRate) external onlyOwner {
        require(newRate <= 1000, "Tax cannot exceed 10%");
        _getDevCoinStorage().transferTaxRate = newRate;
    }

    function setMaxWalletAmount(uint256 newLimit) external onlyOwner {
        _getDevCoinStorage().maxWalletAmount = newLimit;
    }

    function excludeFromFeesAndLimits(address account, bool excluded) external onlyOwner {
        _getDevCoinStorage().isExcludedFromFeesAndLimits[account] = excluded;
    }

    function pause() public onlyOwner { _pause(); }
    function unpause() public onlyOwner { _unpause(); }
    function mint(address to, uint256 amount) public onlyOwner { _mint(to, amount); }

    // --- Core Logic Overrides ---

    function _update(address from, address to, uint256 value)
        internal
        override(ERC20Upgradeable, ERC20PausableUpgradeable, ERC20VotesUpgradeable)
    {
        DevCoinStorage storage $ = _getDevCoinStorage();
        
        bool isMintingOrBurning = (from == address(0) || to == address(0));
        bool isExcluded = $.isExcludedFromFeesAndLimits[from] || $.isExcludedFromFeesAndLimits[to];

        if (!isMintingOrBurning && !isExcluded) {
            // Anti-Whale Check
            if (balanceOf(to) + value > $.maxWalletAmount) {
                revert ExceedsMaxWallet();
            }

            // Tax Logic
            uint256 taxAmount = (value * $.transferTaxRate) / 10000;
            if (taxAmount > 0) {
                super._update(from, $.treasuryWallet, taxAmount);
                value -= taxAmount;
            }
        }

        super._update(from, to, value);
    }

    function supportsInterface(bytes4 interfaceId) public view override(ERC20BridgeableUpgradeable, ERC1363Upgradeable) returns (bool) {
        return super.supportsInterface(interfaceId);
    }

    function nonces(address owner) public view override(ERC20PermitUpgradeable, NoncesUpgradeable) returns (uint256) {
        return super.nonces(owner);
    }
}
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/access/Ownable.sol";

contract RWAProtocol is ERC20, Ownable {

    constructor()
        ERC20("RWA Asset Token", "RWA")
        Ownable(msg.sender)
    {}

    // ====== 1. 资产注册 ======

    struct Asset {
        string assetId;
        string docHash;
        uint256 totalIssued;
        bool exists;
    }

    mapping(string => Asset) public assets;

    function registerAsset(
        string memory assetId,
        string memory docHash
    ) external onlyOwner {
        require(!assets[assetId].exists, "Asset exists");

        assets[assetId] = Asset({
            assetId: assetId,
            docHash: docHash,
            totalIssued: 0,
            exists: true
        });
    }

    // ====== 2. 发行 Token ======

    function issueToken(
        string memory assetId,
        uint256 amount
    ) external onlyOwner {
        require(assets[assetId].exists, "Asset not found");

        assets[assetId].totalIssued += amount;
        _mint(owner(), amount);
    }

    // ====== 3. 销售给用户 ======

    function mintToUser(address user, uint256 amount) external onlyOwner {
        _transfer(owner(), user, amount);
    }

    // ====== 4. 分红 ======

    uint256 public profitPerToken;
    mapping(address => uint256) public claimedProfit;

    function distributeProfit() external payable onlyOwner {
        require(totalSupply() > 0, "No tokens");
        profitPerToken += msg.value / totalSupply();
    }

    function claimProfit() external {
        uint256 holderBalance = balanceOf(msg.sender);
        uint256 totalProfit = holderBalance * profitPerToken;
        uint256 claimable = totalProfit - claimedProfit[msg.sender];

        require(claimable > 0, "Nothing to claim");

        claimedProfit[msg.sender] += claimable;
        payable(msg.sender).transfer(claimable);
    }

    // ====== 5. 兑付销毁 ======

    function burnFromUser(address user, uint256 amount) external onlyOwner {
        _burn(user, amount);
    }
}

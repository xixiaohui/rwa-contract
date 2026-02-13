// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/token/ERC20/extensions/ERC20Burnable.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import "@openzeppelin/contracts/utils/Pausable.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

contract RWAAsset is ERC20, ERC20Burnable, Pausable, Ownable, ReentrancyGuard {
    using SafeERC20 for IERC20;

    IERC20 public immutable usdt;

    uint8 private constant USDT_DECIMALS = 6;
    uint8 private constant TOKEN_DECIMALS = 18;
    uint256 private constant ACC = 1e18;

    enum Status { RAISING, RUNNING, FINISHED, FAILED }
    Status public status;

    uint256 public immutable price;      // USDT price per token (6 decimals)
    uint256 public immutable maxRaise;
    uint256 public immutable minRaise;
    uint256 public immutable deadline;
    uint256 public startTime;
    uint256 public endTime;

    uint256 public totalRaised;

    mapping(address => bool) public whitelisted;
    mapping(address => uint256) public investedAmount;

    // ===== 分红模型 =====
    uint256 public accProfitPerShare;
    mapping(address => uint256) public profitDebt;
    mapping(address => uint256) public pending;

    // ===== Events =====
    event Subscribed(address user, uint256 usdtAmount);
    event Refunded(address user, uint256 amount);
    event ProfitInjected(uint256 amount);
    event Claimed(address user, uint256 amount);
    event Redeemed(address user, uint256 amount);

    constructor(
        address _usdt,
        string memory name_,
        string memory symbol_,
        uint256 _price,
        uint256 _minRaise,
        uint256 _maxRaise,
        uint256 _deadline,
        uint256 _duration
    ) ERC20(name_, symbol_) Ownable(msg.sender) {
        usdt = IERC20(_usdt);
        price = _price;
        minRaise = _minRaise;
        maxRaise = _maxRaise;
        deadline = _deadline;
        endTime = _deadline + _duration;

        status = Status.RAISING;
    }

    // ===== KYC =====
    function setWhitelist(address user, bool ok) external onlyOwner {
        whitelisted[user] = ok;
    }

    function batchWhitelist(address[] calldata users, bool ok) external onlyOwner {
        for (uint i = 0; i < users.length; i++) {
            whitelisted[users[i]] = ok;
        }
    }

    // ===== 禁止转账（RWA核心）=====
    function _update(address from, address to, uint256 amount) internal override {
        require(from == address(0) || to == address(0), "Non-transferable");
        _updateProfit(from);
        _updateProfit(to);
        super._update(from, to, amount);
    }

    // ===== 认购 =====
    function subscribe(uint256 usdtAmount) external whenNotPaused nonReentrant {
        require(status == Status.RAISING, "Not raising");
        require(block.timestamp < deadline, "Ended");
        require(whitelisted[msg.sender], "No KYC");
        require(totalRaised + usdtAmount <= maxRaise, "Over raise");

        usdt.safeTransferFrom(msg.sender, address(this), usdtAmount);

        uint256 tokenAmount =
            (usdtAmount * (10 ** TOKEN_DECIMALS)) /
            (price * (10 ** USDT_DECIMALS));

        investedAmount[msg.sender] += usdtAmount;
        totalRaised += usdtAmount;

        _mint(msg.sender, tokenAmount);

        emit Subscribed(msg.sender, usdtAmount);
    }

    // ===== 募集结束 → 进入运行期 =====
    function startAsset() external onlyOwner {
        require(status == Status.RAISING, "Started");
        require(block.timestamp >= deadline, "Raise not finished");

        if (totalRaised < minRaise) {
            status = Status.FAILED;
            return;
        }

        status = Status.RUNNING;
        startTime = block.timestamp;
    }

    // ===== 募集失败退款 =====
    function refund() external nonReentrant {
        require(status == Status.FAILED, "Not failed");

        uint256 invested = investedAmount[msg.sender];
        require(invested > 0, "Nothing");

        investedAmount[msg.sender] = 0;
        usdt.safeTransfer(msg.sender, invested);

        emit Refunded(msg.sender, invested);
    }

    // ===== 注入利润 =====
    function injectProfit(uint256 amount) external onlyOwner {
        require(status == Status.RUNNING, "Not running");
        require(block.timestamp < endTime, "After end");
        require(totalSupply() > 0, "No holders");

        usdt.safeTransferFrom(msg.sender, address(this), amount);

        accProfitPerShare += (amount * ACC) / totalSupply();

        emit ProfitInjected(amount);
    }

    function _updateProfit(address user) internal {
        if (user == address(0)) return;

        uint256 accumulated =
            (balanceOf(user) * accProfitPerShare) / ACC;

        uint256 owing = accumulated - profitDebt[user];

        if (owing > 0) pending[user] += owing;

        profitDebt[user] = accumulated;
    }

    // ===== 领取分红 =====
    function claim() external nonReentrant {
        _updateProfit(msg.sender);

        uint256 amount = pending[msg.sender];
        require(amount > 0, "No profit");

        pending[msg.sender] = 0;
        usdt.safeTransfer(msg.sender, amount);

        emit Claimed(msg.sender, amount);
    }

    // ===== 到期赎回 =====
    function redeem() external nonReentrant {
        require(status == Status.RUNNING, "Not running");
        require(block.timestamp >= endTime, "Not ended");

        uint256 userToken = balanceOf(msg.sender);
        require(userToken > 0, "No token");

        _updateProfit(msg.sender);

        uint256 principal = investedAmount[msg.sender];
        uint256 profit = pending[msg.sender];

        require(
            usdt.balanceOf(address(this)) >= principal + profit,
            "Pool insufficient"
        );

        pending[msg.sender] = 0;
        investedAmount[msg.sender] = 0;

        _burn(msg.sender, userToken);

        usdt.safeTransfer(msg.sender, principal + profit);

        emit Redeemed(msg.sender, principal + profit);

        if (totalSupply() == 0) {
            status = Status.FINISHED;
        }
    }

    // ===== 紧急暂停 =====
    function pause() external onlyOwner { _pause(); }
    function unpause() external onlyOwner { _unpause(); }
}
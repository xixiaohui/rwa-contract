// contracts/RWAAsset.sol
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";

contract RWAAsset is ERC20 {
    constructor() ERC20("RWA Asset", "RWA") {}

    function mint(address to, uint256 amount) external {
        _mint(to, amount);
    }
}

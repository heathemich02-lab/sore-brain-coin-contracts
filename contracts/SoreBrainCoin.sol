// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {ERC20Capped} from "@openzeppelin/contracts/token/ERC20/extensions/ERC20Capped.sol";

/// @notice Mine-only ERC20. The immutable mining contract is the sole minter.
contract SoreBrainCoin is ERC20Capped {
    address public immutable miner;

    error OnlyMiner();

    constructor(address miningContract)
        ERC20("Sore Brain Coin", "SB")
        ERC20Capped(21_000_000 ether)
    {
        require(miningContract != address(0), "zero miner");
        miner = miningContract;
    }

    function mint(address recipient, uint256 amount) external {
        if (msg.sender != miner) revert OnlyMiner();
        _mint(recipient, amount);
    }
}

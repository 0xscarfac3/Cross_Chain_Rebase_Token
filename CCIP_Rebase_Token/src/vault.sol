// SPDX-License-Identifier: MIT

pragma solidity ^0.8.24;

import {IRebaseToken} from "./Interfaces/IRebaseToken.sol";

contract Vault {
    // we need to pass the token address to the constructor
    // create a deposit function that mints token to the user Equal to the amount of ETH the user has sent
    // create a reedem function that burns tokens from the user and sends the user ETH
    // create way to add rewards to vault

    IRebaseToken private immutable i_rebaseToken;

    event Deposit(address indexed user, uint256 amount);
    event Redeem(address indexed user, uint256 amount);
    
    error Vault__RedeemFailed();

    constructor (IRebaseToken _rebaseToken) {
        i_rebaseToken = _rebaseToken ;
    }

    /**
     * @dev Deposits ETH and mints corresponding tokens
     * @notice : The user will receive the same amount of tokens as the amount of ETH they sent
     */
    function deposit() external payable {
        i_rebaseToken.mint(msg.sender, msg.value);
        emit Deposit(msg.sender, msg.value);
    }

    function redeem(uint256 _amount) external {
        i_rebaseToken.burn(msg.sender, _amount);
        (bool success,) = payable(msg.sender).call{value: _amount}("");

        if(!success) {
            revert Vault__RedeemFailed();
        }

        emit Redeem(msg.sender, _amount);
    }

    receive() external payable {}
    
    function getRebaseToken() external view returns (address) {
        return address(i_rebaseToken);
    }
}
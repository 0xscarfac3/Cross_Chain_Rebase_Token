// SPDX-License-Identifier: MIT

pragma solidity ^0.8.24;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";

/** 
 * @title : RebaseToken
 * @author : 0xscarfac3
 * @notice : This is a cross-chain rebase token that incentivites users to deposit into a vault and gain interest in rewards.
 * @notice : The interest rate in the smart contract can only decrease 
 * @notice : Each user will have their own interest rate that is the global interest rate at the time of depositing 
*/
contract RebaseToken is ERC20, Ownable, AccessControl {
    error RebaseToken__InterestRateCanOnlyDecrease(uint256 oldInterestRate, uint256 newInterestRate);

    uint256 private constant PRECISION_FACTOR = 1e18;
    bytes32 private constant MINT_AND_BURN_ROLE = keccak256("MINT_AND_BURN_ROLE");
    uint256 private s_interestRate = 5e10;
    mapping(address => uint256) private s_userInterestRate;
    mapping(address => uint256) private s_userLastUpdatedTimeStamp;

    event InterestRateSet(uint256 newInterestRate);

    constructor() ERC20("Rebase Token", "RBT") Ownable(msg.sender) {}

    function grantMintAndBurnRole(address _account) external onlyOwner {
        _grantRole(MINT_AND_BURN_ROLE, _account);
    }

    /** 
     * @notice : Set the interest rate in the contract
     * @param _newInterestRate : The new interest rate to set
     * @dev : The interest rate can only decrease
    */
    function setInterestRate(uint256 _newInterestRate) external onlyOwner {
        // Set the interest rate
        if(_newInterestRate < s_interestRate) {
            revert RebaseToken__InterestRateCanOnlyDecrease(s_interestRate, _newInterestRate);
        }

        s_interestRate = _newInterestRate;

        emit InterestRateSet(_newInterestRate);
    }

    /** 
    * @notice : Get the principal balance of user
    * @param _user : The user to get the principal balance for
    * @return : The principal balance of the user
    */
    function principalBalanceOf(address _user) external view returns(uint256) {
        return super.balanceOf(_user);
    }

    /** 
    * @notice : Mint the user tokens when they deposit into the vault
    * @param _to : The user to mint the tokens to
    * @param _amount : The amount of tokens to mint to the user
    */
    function mint(address _to, uint256 _amount) external onlyRole(MINT_AND_BURN_ROLE) {
        _mintAccruedInterest(_to);
        s_userInterestRate[_to] = s_interestRate;
        _mint(_to, _amount);
    }


    /** 
    * @notice : Burn the user tokens when they withdraw from the vault
    * @param _from : The user to burn the tokens from
    * @param _amount : The amount of tokens to burn from the user
    */
    function burn(address _from, uint256 _amount) external onlyRole(MINT_AND_BURN_ROLE) {
        if(_amount == type(uint256).max) {
            _amount = super.balanceOf(_from);
        }
        _mintAccruedInterest(_from);
        _burn(_from, _amount);
    }

    /** 
    * calculate the balance for the user including the interest that has accumulated since the last time the user deposited into the vault
    * (principal balance) + some interest
    * @param _user : The user to calculate the balance for
    * @return : The balance of the user including the interest that has accumulated since the last
    */
    function balanceOf(address _user) public view override returns(uint256) {
        // get the current principal balance of the user (the number of tokens that have been minted to the user)
        // multiply the principal balance by the interest rate to get the current balance of the user
        return balanceOf(_user) * _calculateUserAccumulatedInterestSinceLastUpdate(_user) / PRECISION_FACTOR;
    }

    /** 
    * @notice : Transfer the rebase tokens to another user
    * @param _recipient : The user to transfer the tokens to   
    * @param _amount : The amount of tokens to transfer
    * @dev : The interest that has accumulated since the last time the user deposited into the vault will be minted to the user before the transfer is made     
    */
    function transfer(address _recipient, uint256 _amount) public override returns (bool) {
        _mintAccruedInterest(msg.sender);
        _mintAccruedInterest(_recipient);
        if (_amount == type(uint256).max) {
            _amount = balanceOf(msg.sender);
        }
        if (balanceOf(_recipient) == 0) {
            s_userInterestRate[_recipient] = s_userInterestRate[msg.sender];
        }

        return super.transfer(_recipient, _amount);
    }

    /** 
    * @notice : Transfer the rebase tokens from one user to another
    * @param _sender : The user to transfer the tokens from
    * @param _recipient : The user to transfer the tokens to   
    * @param _amount : The amount of tokens to transfer
    * @return : True if the transfer was successful
    */
    function transferFrom(address _sender, address _recipient, uint256 _amount) public override returns (bool) {
        _mintAccruedInterest(_sender);
        _mintAccruedInterest(_recipient);
        if (_amount == type(uint256).max) {
            _amount = balanceOf(_sender);
        }
        if (balanceOf(_recipient) == 0) {
            s_userInterestRate[_recipient] = s_userInterestRate[_sender];
        }

        return super.transferFrom(_sender, _recipient, _amount);
    }

    /** 
    * @notice : Mint the user the interest that has accumulated since the last time they deposited
    * @param _user : The user to mint the interest to
    */
    function _calculateUserAccumulatedInterestSinceLastUpdate(address _user) internal view returns(uint256 linearInterest) {
        // we need to calculate the interest that has accumulated since the last update
        // this is going to be liner growth with time 
        // 1. calculate the time since the last update
        // 2. calculate the amount of linear growth
        // (principal amount) + (principal amount * user interest rate * time elasped)
        uint256 timeElapsed = block.timestamp - s_userLastUpdatedTimeStamp[_user];
        linearInterest = PRECISION_FACTOR + (s_userInterestRate[_user] * timeElapsed);
    }
    function _mintAccruedInterest(address _user) internal {
        // (1) find current balance of rebase tokens that have been minted to the user -> principal balance
        uint256 previousPrincipalBalance = super.balanceOf(_user);
        // (2) calculate their current balance including any interest -> balanceOf 
        uint256 currentBalance = balanceOf(_user);
        // calclate the number of tokens that need to be minted to the user -> (2) - (1) 
        uint256 balanceIncrease = currentBalance - previousPrincipalBalance;
        // call mint to _mint the tokens to the user
        // set the users last updated timeStamp  
        s_userLastUpdatedTimeStamp[_user] = block.timestamp;
        _mint(_user, balanceIncrease);
    }

    /** 
    * @notice : Get the interest rate that is currently set for the contract
    * @return : The interest rate for the contract
    */
    function getInterestRate() external view returns(uint256) {
        return s_interestRate;
    }

    /** 
    * @notice : Get the interest rate for the user
    * @param _user : The user to get the interest rate for 
    * @return : The interest rate for the user
    */
    function getUserInterestRate(address _user) external view returns(uint256) {
        return s_userInterestRate[_user];
    }
}
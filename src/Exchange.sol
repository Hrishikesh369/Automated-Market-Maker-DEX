//SPDX-License-Identifier: MIT
pragma solidity ^0.8.33;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";

/**
 * @title - Decentralized Exchange (Automated Market Maker)
 * @author - Hrishikesh Mohite
 * @notice - Exchange is inheriting ERC20, because our exchange itself is an ERC-20 contract, as it is responsible for minting and
 *  issuing LP Tokens, ETH ↔ ERC20 TKN AMM with LP token issuance.
 */

contract Exchange is ERC20 {
    address private immutable i_tknAddress;

    constructor(address _tokenAddr) ERC20("LP ETH Token", "lpETH") {
        i_tknAddress = _tokenAddr;
    }

    // getTknReserve returns the balance of `TKN` held by `i_tknAddress` contract
    function getTknReserve() public view returns (uint256 reserve) {
        reserve = ERC20(i_tknAddress).balanceOf(address(this));
    }

    /**
     * @notice -  User adds (ETH & TKN) liquidity and gets minted LP tokens
     * @param _tknAmount - Maximum TKN user is willing to deposit
     */
    function addLiquidity(uint256 _tknAmount) public payable returns (uint256) {
        uint256 lpTokensToMint;
        uint256 ethReservePriorToFunctionCall = address(this).balance - msg.value;
        uint256 tknReserveBalance = getTknReserve();
        // If the reserve is empty, take any user supplied value for initial liquidity
        if (tknReserveBalance == 0) {
            ERC20(i_tknAddress).transferFrom(msg.sender, address(this), _tknAmount);
            lpTokensToMint = msg.value;
            _mint(msg.sender, lpTokensToMint);
            return lpTokensToMint;
        }

        uint256 minTokenAmountRequired = (msg.value * tknReserveBalance) / ethReservePriorToFunctionCall;
        require(_tknAmount >= minTokenAmountRequired, "Insufficient amount of TKN provided");
        ERC20(i_tknAddress).transferFrom(msg.sender, address(this), minTokenAmountRequired);
        lpTokensToMint = (totalSupply() * msg.value) / ethReservePriorToFunctionCall;
        _mint(msg.sender, lpTokensToMint);
        return lpTokensToMint;
    }

    /**
     * @notice - get liquidity(ETH & TKN) back in exchange for lp tokens
     * @param _lpTokens - amount of lp tokens to burn
     * @return - ETH
     * @return - TKN
     */
    function getLiquidity(uint256 _lpTokens) public returns (uint256, uint256) {
        require(_lpTokens > 0, "Amount of tokens to remove must be greater than zero");
        uint256 ethReserveBalance = address(this).balance;
        uint256 lpTokenTotalSupply = totalSupply();

        // Calculate the amount of ETH and tokens to return to the user
        uint256 ethToReturn = (_lpTokens * ethReserveBalance) / lpTokenTotalSupply;
        uint256 tknToReturn = (_lpTokens * getTknReserve()) / lpTokenTotalSupply;

        // Burn the LP tokens from the user, and transfer the ETH and tokens to the user
        _burn(msg.sender, _lpTokens);
        ERC20(i_tknAddress).transfer(msg.sender, tknToReturn);
        (bool success,) = payable(msg.sender).call{value: ethToReturn}("");
        require(success, "Transfer failed");
        return (ethToReturn, tknToReturn);
    }

    /**
     * @notice - ethToTknSwap allows users to swap ETH for TKN
     */
    function ethTotknSwap(uint256 minTknToReceive) public payable {
        uint256 tknReserveBalance = getTknReserve();
        uint256 tknToReceive = _getOutputAmountFromSwap(msg.value, address(this).balance - msg.value, tknReserveBalance);
        require(tknToReceive >= minTknToReceive, "Tokens received are less than minimum tokens expected");
        ERC20(i_tknAddress).transfer(msg.sender, tknToReceive);
    }

    /**
     * @notice - tknToEthSwap allows users to swap TKN for ETH
     */
    function tknToEthSwap(uint256 tknToSwap, uint256 minEthToReceive) public {
        uint256 tknReserveBalance = getTknReserve();
        uint256 ethToReceive = _getOutputAmountFromSwap(tknToSwap, tknReserveBalance, address(this).balance);
        require(ethToReceive >= minEthToReceive, "ETH received is less than minimum ETH expected");
        ERC20(i_tknAddress).transferFrom(msg.sender, address(this), tknToSwap);
        (bool success,) = payable(msg.sender).call{value: ethToReceive}("");
        require(success, "atransaction Failed");
    }

    /**
     * @notice - _getOutputAmountFromSwap calculates the Fees to be received based on xy = (x + dx)(y - dy)
     * @param inputAmount - input amount
     * @param inputReserve - input reserve
     * @param outputReserve - output reserve
     */
    function _getOutputAmountFromSwap(uint256 inputAmount, uint256 inputReserve, uint256 outputReserve)
        private
        pure
        returns (uint256)
    {
        require(inputReserve > 0 && outputReserve > 0, "Reserves must be greater than zero");
        uint256 inputAmountWithFee = inputAmount * 99;
        uint256 numerator = inputAmountWithFee * outputReserve;
        uint256 denominator = (inputReserve * 100) + inputAmountWithFee;
        return numerator / denominator;
    }
}

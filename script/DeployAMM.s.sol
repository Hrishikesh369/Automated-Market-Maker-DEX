//SPDX-License-Identifier: MIT
pragma solidity ^0.8.33;

import {Script} from "forge-std/Script.sol";
import {Exchange} from "../src/Exchange.sol";
import {Tokens} from "../src/Tokens.sol";

contract DeployAMM is Script {
    function run() external {
        vm.startBroadcast();

        Tokens tkn = new Tokens();
        new Exchange(address(tkn));

        vm.stopBroadcast();
    }
}

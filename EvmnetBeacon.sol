// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {BLS} from "./vendor/evmnet/BLS.sol";

/// @notice Pinned evmnet verifier for the proposed Base mainnet opening.
contract EvmnetBeacon {
    bytes32 public constant CHAIN_HASH = 0x04f1e9062b8a81f848fded9c12306733282b2727ecced50032187751166ec8c3;
    uint256 public constant GENESIS = 1727521075;
    uint256 public constant PERIOD = 3;
    string public constant DST = "BLS_SIG_BN254G1_XMD:KECCAK-256_SVDW_RO_NUL_";

    constructor() {
        require(block.chainid == 8453, "Base mainnet only");
    }

    function verifiedEntropy(uint256 round, bytes calldata signature) external view returns (bytes32) {
        if (round == 0 || round > type(uint64).max || signature.length != 64) return bytes32(0);
        BLS.PointG1 memory point = BLS.g1Unmarshal(signature);
        if ((point.x == 0 && point.y == 0) || !BLS.isValidPointG1(point)) return bytes32(0);

        // Evmnet serializes G2 limbs in the reverse order within each pair
        // compared with the BLS library's PointG2 representation.
        BLS.PointG2 memory key = BLS.PointG2(
            [
                0x557ec32c2ad488e4d4f6008f89a346f18492092ccc0d594610de2732c8b808f,
                0x7e1d1d335df83fa98462005690372c643340060d205306a9aa8106b6bd0b382
            ],
            [
                0x297d3a4f9749b33eb2d904c9d9ebf17224150ddd7abd7567a9bec6c74480ee0b,
                0x95685ae3a85ba243747b1b2f426049010f6b73a0cf1d389351d5aaaa1047f6
            ]
        );
        bytes32 message = keccak256(abi.encodePacked(uint64(round)));
        (bool pairingSuccess, bool callSuccess) = BLS.verifySingle(
            point, key, BLS.hashToPoint(bytes(DST), abi.encodePacked(message))
        );
        return pairingSuccess && callSuccess ? sha256(signature) : bytes32(0);
    }
}

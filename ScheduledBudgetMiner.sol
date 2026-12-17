// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";
import {SoreBrainCoin} from "./SoreBrainCoin.sol";

import {EvmnetBeacon} from "./EvmnetBeacon.sol";

/// @notice Proposed Base mainnet candidate.
contract ScheduledBudgetMiner {
    uint256 public constant MAX_BATCH = 20;
    uint256 public constant EPOCH_SECONDS = 1 days;
    uint256 public constant FIRST_YEAR_EPOCHS = 365;
    uint256 public constant EPOCHS_PER_ERA = 1_460;
    uint256 public constant MAX_CATCH_UP = 32;
    uint256 public constant MIN_RESERVE_RELEASE = 5 ether;
    uint256 public constant SCHEDULED_BUDGET = 21_000_000 ether - 31;

    SoreBrainCoin public immutable coin;
    EvmnetBeacon public immutable beacon;
    uint256 public immutable genesisTime;
    uint256 public immutable firstRound;
    uint256 public immutable roundsPerEpoch;
    uint256 public immutable publicationWindow;
    uint256 public immutable target;
    uint256 public nextToSettle;
    uint256 public remainingIssuance = SCHEDULED_BUDGET;
    uint256 public reserve;
    // Includes rounding dust until every wallet with work reconciles.
    uint256 public unclaimedAllocation;
    uint256 public retiredDust;
    mapping(uint256 => uint256) public payoutAt;
    mapping(uint256 => uint256) public remainingClaims;
    mapping(uint256 => uint256) public unclaimedAt;

    mapping(uint256 => bytes32) public epochSeed;
    mapping(bytes32 => bool) public usedProof;
    mapping(uint256 => uint256) public totalWork;
    mapping(uint256 => uint256) public settledDivisor;
    mapping(uint256 => mapping(address => uint256)) public work;
    mapping(uint256 => mapping(address => bool)) public redeemed;

    event EpochActivated(uint256 indexed epoch, uint256 indexed round, bytes32 seed);
    event WorkAdmitted(uint256 indexed epoch, address indexed recipient, uint256 count);
    event EpochSettled(uint256 indexed epoch, uint256 acceptedWork, uint256 divisor);
    event ReserveAccounting(uint256 indexed epoch, uint256 credited, uint256 released, uint256 payout);
    event EpochRedeemed(uint256 indexed epoch, address indexed recipient, uint256 amount);

    constructor(
        uint256 opensAt,
        uint256 publishWithin,
        uint256 difficultyBits
    ) {
        require(block.chainid == 8453, "Base mainnet only");
        // Create the capped token first so it remains the miner's nonce-one CREATE.
        coin = new SoreBrainCoin(address(this));
        beacon = new EvmnetBeacon();
        uint256 beaconGenesis = beacon.GENESIS();
        uint256 beaconPeriod = beacon.PERIOD();
        require(opensAt > block.timestamp && opensAt >= beaconGenesis, "invalid opening");
        require(opensAt - block.timestamp >= 1 days, "opening notice too short");
        require((opensAt - beaconGenesis) % beaconPeriod == 0, "opening not on beacon round");
        require(publishWithin != 0 && publishWithin < EPOCH_SECONDS, "invalid publication window");
        require(difficultyBits >= 20 && difficultyBits <= 24, "unsupported difficulty");

        // The beacon's round 1 is scheduled at its genesis timestamp.
        firstRound = 1 + (opensAt - beaconGenesis) / beaconPeriod;
        require(firstRound <= type(uint64).max, "unsupported beacon round");
        roundsPerEpoch = EPOCH_SECONDS / beaconPeriod;
        publicationWindow = publishWithin;
        genesisTime = opensAt;
        uint256 attempts = 1 << difficultyBits;
        target = type(uint256).max / attempts;

    }

    function currentEpoch() public view returns (uint256) {
        require(block.timestamp >= genesisTime, "mining not open");
        return (block.timestamp - genesisTime) / EPOCH_SECONDS;
    }

    function activate(uint256 epoch, bytes calldata signature) external {
        require(epoch == currentEpoch(), "epoch closed");
        require((block.timestamp - genesisTime) % EPOCH_SECONDS < publicationWindow, "publication window closed");
        require(epochSeed[epoch] == bytes32(0), "already activated");
        uint256 round = firstRound + epoch * roundsPerEpoch;
        bytes32 entropy = beacon.verifiedEntropy(round, signature);
        require(entropy != bytes32(0), "unverified entropy");
        bytes32 seed = keccak256(abi.encode(block.chainid, address(this), address(beacon), epoch, round, entropy));
        require(seed != bytes32(0), "invalid seed");
        epochSeed[epoch] = seed;
        emit EpochActivated(epoch, round, seed);
    }

    function budgetAt(uint256 epoch) public pure returns (uint256) {
        if (epoch < FIRST_YEAR_EPOCHS) {
            return _dailyAllocation(4_200_000 ether, FIRST_YEAR_EPOCHS, epoch);
        }
        uint256 later = epoch - FIRST_YEAR_EPOCHS;
        uint256 eraBudget = uint256(8_400_000 ether) >> (later / EPOCHS_PER_ERA);
        return _dailyAllocation(eraBudget, EPOCHS_PER_ERA, later % EPOCHS_PER_ERA);
    }

    function _dailyAllocation(uint256 eraBudget, uint256 daysInEra, uint256 day) private pure returns (uint256) {
        return eraBudget * (day + 1) / daysInEra - eraBudget * day / daysInEra;
    }

    function proofHash(address recipient, uint256 epoch, uint256 nonce) public view returns (bytes32) {
        bytes32 seed = epochSeed[epoch];
        require(seed != bytes32(0), "epoch inactive");
        return keccak256(abi.encodePacked(block.chainid, address(this), seed, recipient, epoch, nonce));
    }

    function admit(uint256 epoch, uint256[] calldata nonces) external {
        require(epoch == currentEpoch(), "epoch closed");
        // Reserve-only periods require the closed-period cursor to be current so
        // an admission cannot promise a reserve already committed to an earlier day.
        require(budgetAt(epoch) != 0 || (nextToSettle == epoch && reserve != 0), "no current reward budget");
        uint256 count = nonces.length;
        require(count != 0 && count <= 50, "bad batch");
        for (uint256 i; i < count; ++i) {
            bytes32 digest = proofHash(msg.sender, epoch, nonces[i]);
            require(uint256(digest) <= target && !usedProof[digest], "invalid or replayed proof");
            usedProof[digest] = true;
        }
        totalWork[epoch] += count;
        if (work[epoch][msg.sender] == 0) ++remainingClaims[epoch];
        work[epoch][msg.sender] += count;
        emit WorkAdmitted(epoch, msg.sender, count);
    }

    function settle(uint256 epoch) external {
        require(epoch == nextToSettle && epoch < currentEpoch(), "cannot settle");
        _settle(epoch);
    }

    function settleThrough(uint256 endExclusive) external {
        uint256 first = nextToSettle;
        require(endExclusive > first && endExclusive <= currentEpoch() &&
            endExclusive - first <= MAX_CATCH_UP, "invalid catch-up");
        for (uint256 epoch = first; epoch < endExclusive; ++epoch) _settle(epoch);
    }

    function _settle(uint256 epoch) private {
        uint256 budget = budgetAt(epoch);
        uint256 total = totalWork[epoch];
        remainingIssuance -= budget;
        nextToSettle = epoch + 1;
        if (total == 0) {
            reserve += budget;
            emit ReserveAccounting(epoch, budget, 0, 0);
        } else {
            uint256 release = Math.min(reserve, Math.max(budget / 10, MIN_RESERVE_RELEASE));
            reserve -= release;
            uint256 payout = budget + release;
            payoutAt[epoch] = payout;
            unclaimedAt[epoch] = payout;
            unclaimedAllocation += payout;
            settledDivisor[epoch] = total;
            emit ReserveAccounting(epoch, 0, release, payout);
        }
        emit EpochSettled(epoch, total, total);
    }

    function redeem(uint256[] calldata epochs) external {
        uint256 count = epochs.length;
        require(count != 0 && count <= MAX_BATCH, "bad batch");
        uint256 payout;
        for (uint256 i; i < count; ++i) {
            uint256 epoch = epochs[i];
            uint256 divisor = settledDivisor[epoch];
            uint256 countForRecipient = work[epoch][msg.sender];
            require(divisor != 0 && countForRecipient != 0 && !redeemed[epoch][msg.sender], "ineligible epoch");
            uint256 reward = Math.mulDiv(payoutAt[epoch], countForRecipient, divisor);
            redeemed[epoch][msg.sender] = true;
            payout += reward;
            unclaimedAt[epoch] -= reward;
            unclaimedAllocation -= reward;
            if (--remainingClaims[epoch] == 0) {
                uint256 dust = unclaimedAt[epoch];
                delete unclaimedAt[epoch];
                unclaimedAllocation -= dust;
                retiredDust += dust;
            }
            emit EpochRedeemed(epoch, msg.sender, reward);
        }
        if (payout != 0) coin.mint(msg.sender, payout);
    }
}

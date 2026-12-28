// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

import {GoodSavings} from "./goodbuild/GoodSavings.sol";
import {GoodBuildContext} from "./goodbuild/GoodBuildContext.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {ShortString, ShortStrings} from "@openzeppelin/contracts/utils/ShortStrings.sol";

contract CampusPot is GoodSavings {
    constructor(IERC20 gd_) GoodSavings(gd_) {}
}

error InvalidContribution();
error InvalidPublisher();
error AlreadySetUp();

abstract contract PooledCampusApp is ReentrancyGuard, GoodBuildContext {
    using SafeERC20 for IERC20;
    IERC20 public immutable gd;
    CampusPot public pot;
    address public publisher;
    // A shared master copy (D252): deployed once with publisher_ = 0. Each person's app is then a tiny pointer to it
    // (EIP-1167), set up by setUp() while the pointer is being created, with its own fresh pointer to potTemplate.
    CampusPot public immutable potTemplate;
    ShortString private immutable goal;

    // The person's own wallet, passed in: the app is deployed by GoodBuild's daily contract (CREATE2), so
    // msg.sender here would be that contract, and nobody could ever use the publisher's functions.
    constructor(IERC20 gd_, string memory goal_, address publisher_) {
        gd = gd_;
        goal = ShortStrings.toShortString(goal_);
        if (publisher_ == address(0)) {
            potTemplate = new CampusPot(gd_);
        } else {
            _start(publisher_, new CampusPot(gd_));
        }
    }

    /// Runs only while a pointer to the master is being created: a contract has no code until its creation ends, so
    /// this can never run on the master itself, on a standalone app, on a pointer that is already live, or twice.
    /// pot_ must be a new, empty pointer to potTemplate (the pointer's creation code makes it just before).
    function setUp(address publisher_, CampusPot pot_) external {
        if (address(this).code.length != 0 || address(potTemplate) == address(0)) revert AlreadySetUp();
        bytes32 copy = keccak256(abi.encodePacked(hex"363d3d373d3d3d363d73", address(potTemplate), hex"5af43d82803e903d91602b57fd5bf3"));
        if (address(pot_).codehash != copy || pot_.goalCount() != 0) revert InvalidContribution();
        _start(publisher_, pot_);
    }

    function _start(address publisher_, CampusPot pot_) private {
        if (publisher_ == address(0)) revert InvalidPublisher();
        publisher = publisher_;
        pot = pot_;
        pot_.createGoal(ShortStrings.toString(goal), 0, 0);
        _begin();
    }

    /// A product's own starting values, for a standalone app and a pointer alike.
    function _begin() internal virtual {}

    function _collect(address from, uint256 amount) internal {
        if (amount == 0) revert InvalidContribution();
        gd.safeTransferFrom(from, address(this), amount);
        gd.forceApprove(address(pot), amount);
        pot.deposit(1, amount);
    }

    function _pay(address recipient, uint256 amount) internal {
        pot.withdraw(1, amount);
        gd.safeTransfer(recipient, amount);
    }
}

error PledgesClosed();
error RefundsUnavailable();
error NoPledgeToRefund();
error CampaignPayoutUnavailable();

contract CowrieLaunch8fad is PooledCampusApp {
    struct Entry {
        uint256 id;
        string title;
        address person;
        uint256 amount;
        uint8 state;
    }

    uint256 public constant GOAL = 10000 ether;
    uint256 public deadline;
    uint256 public raised;
    bool public released;
    mapping(address => uint256) public pledged;
    Entry[] private ledger;

    constructor(IERC20 gd_, address publisher_) PooledCampusApp(gd_, "Lab 3 rechargeable lamps", publisher_) {}

    function _begin() internal override {
        deadline = block.timestamp + 14 days;
    }

    function pledge(uint256 amount) external nonReentrant {
        if (block.timestamp >= deadline) revert PledgesClosed();
        _collect(_msgSender(), amount);
        pledged[_msgSender()] += amount;
        raised += amount;
        ledger.push(Entry(ledger.length + 1, "Lamp fund pledge", _msgSender(), amount, 0));
    }

    function claimRefund() external nonReentrant {
        if (!(block.timestamp >= deadline && raised < GOAL)) revert RefundsUnavailable();
        uint256 amount = pledged[_msgSender()];
        if (amount == 0) revert NoPledgeToRefund();
        pledged[_msgSender()] = 0;
        _pay(_msgSender(), amount);
    }

    function collectFund() external nonReentrant {
        if (!(_msgSender() == publisher && block.timestamp >= deadline && raised >= GOAL && !released)) revert CampaignPayoutUnavailable();
        released = true;
        _pay(publisher, raised);
    }

    function dashboard(address user) external view returns (uint256[4] memory m, Entry[] memory rows) {
        uint256 status;
        if (block.timestamp < deadline) status = 1;
        else if (raised < GOAL && pledged[user] > 0) status = 2;
        else if (raised >= GOAL && user == publisher && !released) status = 3;
        m = [raised, GOAL, deadline, status];
        uint256 size = ledger.length < 8 ? ledger.length : 8;
        rows = new Entry[](size);
        for (uint256 i; i < size; ++i) rows[i] = ledger[ledger.length - 1 - i];
    }
}

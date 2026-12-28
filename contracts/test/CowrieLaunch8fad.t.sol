// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test, Actor} from "@goodbuild/Test.sol";
import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";

interface PaymentObserver { function onFixturePayment() external; }

contract CallbackDollar is ERC20 {
    PaymentObserver private observer;
    uint256 public callbacks;

    constructor() ERC20("Test Dollar", "TEST") {}
    function mint(address to, uint256 amount) external { _mint(to, amount); }
    function observe(PaymentObserver next) external { observer = next; }

    function _update(address from, address to, uint256 amount) internal override {
        super._update(from, to, amount);
        PaymentObserver next = observer;
        if (address(next) != address(0)) {
            delete observer;
            ++callbacks;
            next.onFixturePayment();
        }
    }
}

import {CowrieLaunch8fad} from "../CowrieLaunch8fad.sol";

contract CowrieLaunch8fadTest is Test, PaymentObserver {
    CallbackDollar private gd;
    CowrieLaunch8fad private app;
    Actor private guest;
    Actor private another;
    bool private nestedBlocked;

    function setUp() public {
        gd = new CallbackDollar();
        app = new CowrieLaunch8fad(gd, address(this));
        guest = newActor();
        another = newActor();
        gd.mint(address(this), 10000 ether);
        gd.mint(address(guest), 10000 ether);
        gd.approve(address(app), 10000 ether);
        
    }

    function testExploitUnauthorizedCall() public {
        app.pledge(500 ether);
        expectRevert(guest, address(app), abi.encodeCall(app.collectFund, ()), "only the publisher can collect a successful campaign");
        expectRevert(guest, address(app.pot()), abi.encodeWithSignature("withdraw(uint256,uint256)", 1, 500 ether), "the pledge stays in custody");
    }

    function testExploitReentrancy() public {
        gd.observe(this);
        app.pledge(500 ether);
        assertEq(gd.callbacks(), 1, "ERC20 observer ran during payment");
        assertTrue(nestedBlocked, "the nested operation was blocked");
        assertEq(app.raised(), 500 ether, "credited one pledge");
    }

    function onFixturePayment() external {
        require(msg.sender == address(gd));
        try app.pledge(500 ether) {} catch { nestedBlocked = true; }
    }

    function testOwnerIsTheWalletPassedIn() public {
        assertEq(app.publisher(), address(this), "the wallet passed in is the publisher");
    }

    function testExploitDonationInflation() public {
        gd.transfer(address(app.pot()), 1000 ether);
        app.pledge(1 ether);
        assertEq(app.pledged(address(this)), 1 ether, "donation does not change a pledge");
        assertEq(app.raised(), 1 ether, "untracked donation does not count toward goal");
    }
}

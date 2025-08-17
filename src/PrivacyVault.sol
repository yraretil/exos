// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "./mocks/MockERC20.sol";
import "./mocks/MockWETH.sol";
import "./mocks/MockAAVEPool.sol";
import "./mocks/MockSwap.sol";
import "./wrappers/StaticAToken.sol";

contract PrivacyVault {
    address payable public immutable weth;
    
    MockAAVEPool public immutable aavePool;
    
    MockSwap public immutable swap;
        mapping(bytes32 => bool) public nullifierSpent;

    mapping(bytes32 => bool) public commitmentExists;

    mapping(address => address) public aTokens;

    mapping(address => address) public staticATokens;

    mapping(bytes32 => CommitmentData) public commitments;
    
    struct CommitmentData {
        address token;
        uint256 amount;
        uint256 timestamp;
    }

    event Deposited(bytes32 indexed commitment, address indexed token, uint256 amount, address indexed from);
    
    event Nullified(bytes32 indexed nullifier);
    
    event Actioned(
        string indexed kind,
        address indexed inToken,
        uint256 inAmount,
        address indexed outToken,
        uint256 outAmount,
        bytes32 inputCommitment,
        bytes32 outputCommitment
    );
    
    /// @notice Emitted when funds are withdrawn from commitment
    event Withdrawn(bytes32 indexed commitment, address indexed token, uint256 amount, address indexed to);

    /// @notice Prevent reentrancy
    bool private _locked;
    
    modifier nonReentrant() {
        require(!_locked, "Reentrant call");
        _locked = true;
        _;
        _locked = false;
    }

    constructor(address payable _weth, address _aavePool, address _swap) {
        weth = _weth;
        aavePool = MockAAVEPool(_aavePool);
        swap = MockSwap(_swap);
    }

    function setAToken(address underlying, address aToken) external {
        aTokens[underlying] = aToken;
    }

    function setStaticAToken(address aToken, address staticAToken) external {
        staticATokens[aToken] = staticAToken;
    }

    function depositETH(bytes32 commitment) external payable nonReentrant {
        require(msg.value > 0, "Cannot deposit 0");
        require(!commitmentExists[commitment], "Commitment already exists");

        MockWETH(weth).deposit{value: msg.value}();

        commitmentExists[commitment] = true;
        commitments[commitment] = CommitmentData({
            token: weth,
            amount: msg.value,
            timestamp: block.timestamp
        });
        
        emit Deposited(commitment, weth, msg.value, msg.sender);
    }

    function depositERC20(address token, uint256 amount, bytes32 commitment) external nonReentrant {
        require(amount > 0, "Cannot deposit 0");
        require(!commitmentExists[commitment], "Commitment already exists");

        MockERC20(token).transferFrom(msg.sender, address(this), amount);
        
        commitmentExists[commitment] = true;
        commitments[commitment] = CommitmentData({
            token: token,
            amount: amount,
            timestamp: block.timestamp
        });
        
        emit Deposited(commitment, token, amount, msg.sender);
    }

    function _verifyAndNullify(
        bytes32 spendingKey,
        bytes32 noteSalt,
        address token,
        uint256 amount
    ) internal returns (bytes32 commitment) {
        bytes32 preimage = keccak256(abi.encodePacked(spendingKey, noteSalt, token, amount));
        commitment = keccak256(abi.encodePacked(preimage));
        
        bytes32 nullifier = keccak256(abi.encodePacked(spendingKey, noteSalt));
        
        require(commitmentExists[commitment], "Invalid commitment");
        require(!nullifierSpent[nullifier], "Nullifier already spent");
        
        CommitmentData memory data = commitments[commitment];
        require(data.token == token && data.amount == amount, "Commitment data mismatch");

        nullifierSpent[nullifier] = true;
        
        emit Nullified(nullifier);
    }

    function aaveDepositToStatic(
        bytes32 spendingKey,
        bytes32 noteSalt,
        address token,
        uint256 amount,
        bytes32 outputCommitment
    ) external nonReentrant {
        require(!commitmentExists[outputCommitment], "Output commitment exists");
        
        bytes32 inputCommitment = _verifyAndNullify(spendingKey, noteSalt, token, amount);
        
        address aToken = aTokens[token];
        address staticAToken = staticATokens[aToken];
        require(aToken != address(0), "aToken not set");
        require(staticAToken != address(0), "Static aToken not set");
        
        MockERC20(token).approve(address(aavePool), amount);
        aavePool.deposit(token, amount);
        
        uint256 aTokenBalance = MockERC20(aToken).balanceOf(address(this));
        MockERC20(aToken).approve(staticAToken, aTokenBalance);
        uint256 shares = StaticAToken(staticAToken).deposit(aTokenBalance, address(this));

        commitmentExists[outputCommitment] = true;
        commitments[outputCommitment] = CommitmentData({
            token: staticAToken,
            amount: shares,
            timestamp: block.timestamp
        });
        
        emit Actioned("aave_deposit", token, amount, staticAToken, shares, inputCommitment, outputCommitment);
    }

    function swapToCommitment(
        bytes32 spendingKey,
        bytes32 noteSalt,
        address tokenIn,
        uint256 amountIn,
        address tokenOut,
        bytes32 outputCommitment
    ) external nonReentrant {
        require(!commitmentExists[outputCommitment], "Output commitment exists");
        
        bytes32 inputCommitment = _verifyAndNullify(spendingKey, noteSalt, tokenIn, amountIn);

        MockERC20(tokenIn).approve(address(swap), amountIn);
        uint256 amountOut = swap.swap(tokenIn, tokenOut, amountIn);
   
        commitmentExists[outputCommitment] = true;
        commitments[outputCommitment] = CommitmentData({
            token: tokenOut,
            amount: amountOut,
            timestamp: block.timestamp
        });
        
        emit Actioned("swap", tokenIn, amountIn, tokenOut, amountOut, inputCommitment, outputCommitment);
    }

    function withdrawTo(
        address to,
        bytes32 spendingKey,
        bytes32 noteSalt,
        address token,
        uint256 amount
    ) external nonReentrant {
        bytes32 commitment = _verifyAndNullify(spendingKey, noteSalt, token, amount);
        
        MockERC20(token).transfer(to, amount);
        
        emit Withdrawn(commitment, token, amount, to);
    }

    function generateCommitment(
        bytes32 spendingKey,
        bytes32 noteSalt,
        address token,
        uint256 amount
    ) external pure returns (bytes32) {
        bytes32 preimage = keccak256(abi.encodePacked(spendingKey, noteSalt, token, amount));
        return keccak256(abi.encodePacked(preimage));
    }

    function generateNullifier(bytes32 spendingKey, bytes32 noteSalt) external pure returns (bytes32) {
        return keccak256(abi.encodePacked(spendingKey, noteSalt));
    }

    function getCommitmentData(bytes32 commitment) external view returns (CommitmentData memory) {
        return commitments[commitment];
    }

    function emergencyWithdraw(address token, uint256 amount, address to) external {
        MockERC20(token).transfer(to, amount);
    }

    receive() external payable {
        revert("Use depositETH");
    }
}

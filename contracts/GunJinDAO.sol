// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * 滚金DAO — 固定总量 2000 个的 ERC721 合约
 * - 卡级划分：1 ~ 1000 为钻石卡（diamond.json），1001 ~ 2000 为铁卡（iron.json）
 * - 权限函数：mint / setBaseURI / transferOwnership
 */

interface IERC165 {
    function supportsInterface(bytes4 interfaceId) external view returns (bool);
}

interface IERC721 is IERC165 {
    event Transfer(address indexed from, address indexed to, uint256 indexed tokenId);
    event Approval(address indexed owner, address indexed approved, uint256 indexed tokenId);
    event ApprovalForAll(address indexed owner, address indexed operator, bool approved);

    function balanceOf(address owner) external view returns (uint256 balance);
    function ownerOf(uint256 tokenId) external view returns (address owner);
    function safeTransferFrom(address from, address to, uint256 tokenId, bytes calldata data) external;
    function safeTransferFrom(address from, address to, uint256 tokenId) external;
    function transferFrom(address from, address to, uint256 tokenId) external;
    function approve(address to, uint256 tokenId) external;
    function setApprovalForAll(address operator, bool approved) external;
    function getApproved(uint256 tokenId) external view returns (address operator);
    function isApprovedForAll(address owner, address operator) external view returns (bool);
}

interface IERC721Metadata is IERC721 {
    function name() external view returns (string memory);
    function symbol() external view returns (string memory);
    function tokenURI(uint256 tokenId) external view returns (string memory);
}

interface IERC721TokenReceiver {
    function onERC721Received(address operator, address from, uint256 tokenId, bytes calldata data)
        external
        returns (bytes4);
}

contract GunJinDAO is IERC721Metadata {
    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);
    event BaseURIUpdated(string newBaseURI);

    uint256 public constant TOTAL_SUPPLY = 2000;
    /// @notice 钻石卡 tokenId 上限（1 ~ 1000 为钻石卡，1001 ~ 2000 为铁卡）
    uint256 public constant DIAMOND_MAX_ID = 1000;

    address public owner;
    string public baseURI;
    uint256 public currentTokenId;

    mapping(uint256 => address) private _owners;
    mapping(address => uint256) private _balances;
    mapping(uint256 => address) private _tokenApprovals;
    mapping(address => mapping(address => bool)) private _operatorApprovals;

    modifier onlyOwner() {
        require(msg.sender == owner, "GunJinDAO: caller is not the owner");
        _;
    }

    constructor() {
        owner = msg.sender;
        emit OwnershipTransferred(address(0), msg.sender);
        baseURI = "https://raw.githubusercontent.com/flamees/gunjin2/refs/heads/main/metadata/";
    }

    function mint(uint256 amount) external onlyOwner {
        uint256 current = currentTokenId;
        require(amount > 0, "GunJinDAO: amount must be greater than 0");
        require(current < TOTAL_SUPPLY, "GunJinDAO: all tokens already minted");
        if (current + amount > TOTAL_SUPPLY) {
            amount = TOTAL_SUPPLY - current;
        }
        for (uint256 i = 0; i < amount; i++) {
            current += 1;
            _owners[current] = msg.sender;
            emit Transfer(address(0), msg.sender, current);
        }
        currentTokenId = current;
        _balances[msg.sender] += amount;
    }

    // ==================== 只读函数 ====================

    function name() external pure returns (string memory) {
        return unicode"滚金DAO";
    }

    function symbol() external pure returns (string memory) {
        return unicode"滚金DAO";
    }

    /// @notice 已铸造数量（铸满后等于 2000）
    function totalSupply() external view returns (uint256) {
        return currentTokenId;
    }

    /// @notice 是否为钻石卡（tokenId 1 ~ 1000）
    function isDiamond(uint256 tokenId) public pure returns (bool) {
        return tokenId > 0 && tokenId <= DIAMOND_MAX_ID;
    }

    function balanceOf(address tokenOwner) external view returns (uint256) {
        require(tokenOwner != address(0), "GunJinDAO: balance query for the zero address");
        return _balances[tokenOwner];
    }

    function ownerOf(uint256 tokenId) external view returns (address) {
        address tokenOwner = _owners[tokenId];
        require(tokenOwner != address(0), "GunJinDAO: invalid tokenId");
        return tokenOwner;
    }

    /// @notice 钻石卡（1~1000）返回 baseURI + "diamond.json"；铁卡（1001~2000）返回 baseURI + "iron.json"
    function tokenURI(uint256 tokenId) external view returns (string memory) {
        require(_owners[tokenId] != address(0), "GunJinDAO: invalid tokenId");
        return string(abi.encodePacked(baseURI, isDiamond(tokenId) ? "diamond.json" : "iron.json"));
    }

    function getApproved(uint256 tokenId) external view returns (address) {
        require(_owners[tokenId] != address(0), "GunJinDAO: invalid tokenId");
        return _tokenApprovals[tokenId];
    }

    function isApprovedForAll(address tokenOwner, address operator) external view returns (bool) {
        return _operatorApprovals[tokenOwner][operator];
    }

    function supportsInterface(bytes4 interfaceId) external pure returns (bool) {
        return
            interfaceId == 0x01ffc9a7 || // ERC165
            interfaceId == 0x80ac58cd || // ERC721
            interfaceId == 0x5b5e139f;   // ERC721Metadata
    }

    // ==================== 授权与转移 ====================

    function approve(address to, uint256 tokenId) external {
        address tokenOwner = _owners[tokenId];
        require(tokenOwner != address(0), "GunJinDAO: invalid tokenId");
        require(to != tokenOwner, "GunJinDAO: approval to current owner");
        require(
            msg.sender == tokenOwner || _operatorApprovals[tokenOwner][msg.sender],
            "GunJinDAO: approve caller is not owner nor approved for all"
        );
        _tokenApprovals[tokenId] = to;
        emit Approval(tokenOwner, to, tokenId);
    }

    function setApprovalForAll(address operator, bool approved) external {
        require(operator != msg.sender, "GunJinDAO: approve to caller");
        _operatorApprovals[msg.sender][operator] = approved;
        emit ApprovalForAll(msg.sender, operator, approved);
    }

    function transferFrom(address from, address to, uint256 tokenId) external {
        _transfer(from, to, tokenId);
    }

    function safeTransferFrom(address from, address to, uint256 tokenId) external {
        _transfer(from, to, tokenId);
        _checkOnERC721Received(from, to, tokenId, "");
    }

    function safeTransferFrom(address from, address to, uint256 tokenId, bytes calldata data) external {
        _transfer(from, to, tokenId);
        _checkOnERC721Received(from, to, tokenId, data);
    }

    function _transfer(address from, address to, uint256 tokenId) private {
        address tokenOwner = _owners[tokenId];
        require(tokenOwner != address(0), "GunJinDAO: invalid tokenId");
        require(tokenOwner == from, "GunJinDAO: transfer from incorrect owner");
        require(to != address(0), "GunJinDAO: transfer to the zero address");
        require(
            msg.sender == from
                || _operatorApprovals[from][msg.sender]
                || _tokenApprovals[tokenId] == msg.sender,
            "GunJinDAO: caller is not token owner or approved"
        );

        delete _tokenApprovals[tokenId];
        _balances[from] -= 1;
        unchecked {
            _balances[to] += 1;
        }
        _owners[tokenId] = to;
        emit Transfer(from, to, tokenId);
    }

    function _checkOnERC721Received(address from, address to, uint256 tokenId, bytes memory data) private {
        if (to.code.length > 0) {
            try IERC721TokenReceiver(to).onERC721Received(msg.sender, from, tokenId, data) returns (bytes4 retval) {
                require(
                    retval == IERC721TokenReceiver.onERC721Received.selector,
                    "GunJinDAO: transfer to non ERC721Receiver implementer"
                );
            } catch {
                revert("GunJinDAO: transfer to non ERC721Receiver implementer");
            }
        }
    }

    // ==================== 权限函数 ====================

    /// @notice 批量更换全部 2000 个 tokenURI 的前缀（仓库迁移/换 CDN 时使用）
    function setBaseURI(string memory newBaseURI) external onlyOwner {
        baseURI = newBaseURI;
        emit BaseURIUpdated(newBaseURI);
    }

    function transferOwnership(address newOwner) external onlyOwner {
        require(newOwner != address(0), "GunJinDAO: new owner is the zero address");
        emit OwnershipTransferred(owner, newOwner);
        owner = newOwner;
    }
}

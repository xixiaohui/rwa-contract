// import { ethers } from "ethers";
// import * as dotenv from "dotenv";
// import fs from "fs";

// dotenv.config();

// async function main() {
//   const provider = new ethers.JsonRpcProvider(process.env.RPC_URL);
//   const wallet = new ethers.Wallet(
//     process.env.DEPLOYER_PRIVATE_KEY!,
//     provider
//   );

//   const artifact = JSON.parse(
//     fs.readFileSync("./artifacts/contracts/RWAAsset.sol/RWAAsset.json", "utf8")
//   );

//   const factory = new ethers.ContractFactory(
//     artifact.abi,
//     artifact.bytecode,
//     wallet
//   );

//   const contract = await factory.deploy();
//   await contract.waitForDeployment();

//   console.log("Deployed to:", await contract.getAddress());
// }

// main();

import { ethers } from "ethers";
import fs from "fs";
import * as dotenv from "dotenv";
// import { decryptPrivateKey } from "./wallet-crypto";

dotenv.config();

// 读取加密私钥并解密
// const encryptedKey = "U2FsdGVkX1+XXXXX=="; // 从数据库或文件
// const privateKey = decryptPrivateKey(encryptedKey);

const privateKey="0xa4da191200a39ac37d3fcbfc9ab70a1609401bfa2c6e0c2a774872044456dfa8"

async function main() {
  // 连接 Sepolia RPC
  const provider = new ethers.JsonRpcProvider(process.env.RPC_URL);
  const wallet = new ethers.Wallet(privateKey, provider);

  // 读取编译好的合约产物
  const artifact = JSON.parse(
    fs.readFileSync("./artifacts/contracts/RWAAsset.sol/RWAAsset.json", "utf8")
  );

  // 合约工厂
  const factory = new ethers.ContractFactory(artifact.abi, artifact.bytecode, wallet);

  // 部署
  const contract = await factory.deploy();
  await contract.waitForDeployment();

  console.log("✅ RWAAsset deployed at:", await contract.getAddress());
}

main().catch(console.error);




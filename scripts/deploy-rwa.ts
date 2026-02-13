import { ethers } from "ethers";
import fs from "fs";
import dotenv from "dotenv";

dotenv.config();

async function main() {
  const provider = new ethers.JsonRpcProvider(process.env.RPC_URL);
  const wallet = new ethers.Wallet(
    process.env.DEPLOYER_PRIVATE_KEY!,
    provider
  );

  console.log("Deploying with:", wallet.address);

  const artifact = JSON.parse(
    fs.readFileSync(
      "./artifacts/contracts/RWAProtocolV2.sol/RWAProtocolV2.json",
      "utf8"
    )
  );

  const factory = new ethers.ContractFactory(
    artifact.abi,
    artifact.bytecode,
    wallet
  );

  const contract = await factory.deploy();
  await contract.waitForDeployment();

  const address = await contract.getAddress();

  console.log("✅ RWAProtocol deployed at:", address);

  // 写入 deployed.json 给 Next.js 用
  fs.writeFileSync(
    "./deployed_rwa.json",
    JSON.stringify({ RWAProtocol: address }, null, 2)
  );
}

main();

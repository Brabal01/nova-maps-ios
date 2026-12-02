"""One public Overpass sample. Use manually or in the optional Actions job."""

import argparse
import collections
import json
from urllib.error import URLError
from urllib.parse import quote, urlencode
from urllib.request import Request, urlopen

HIGHWAYS = ("motorway|trunk|primary|secondary|tertiary|unclassified|residential|living_street|service|track|road|"
            "motorway_link|trunk_link|primary_link|secondary_link|tertiary_link")
TILES = {
    "Olomouc": (49.578, 17.238, 49.602, 17.262),
    "Brno": (49.178, 16.598, 49.202, 16.622),
    "Prague": (50.078, 14.418, 50.102, 14.442),
    "Valasske Mezirici": (49.458, 17.958, 49.482, 17.982),
    "Vienna": (48.198, 16.358, 48.222, 16.382),
}
LIMIT = 4 * 1024 * 1024


def verify(place: str) -> None:
    bounds = ",".join(f"{coordinate:.5f}" for coordinate in TILES[place])
    query = (f'[out:json][timeout:12][maxsize:33554432];way[highway~"^({HIGHWAYS})$"]({bounds})->.roads;'
             '.roads out body geom;rel(bw.roads)[type=restriction];out body;')
    request = Request("https://overpass-api.de/api/interpreter?" + urlencode({"data": query}, quote_via=quote),
                      headers={"User-Agent": "NovaMaps/1.3 public coverage smoke test"})
    with urlopen(request, timeout=30) as reply:
        body = reply.read(LIMIT + 1)
    if len(body) > LIMIT:
        raise ValueError("The sample exceeded the application's response limit")
    report(place, body)


def report(place: str, body: bytes) -> None:
    payload = json.loads(body)
    if payload.get("remark") or not payload.get("osm3s", {}).get("timestamp_osm_base"):
        raise ValueError("Overpass reports an incomplete or invalid result")
    ways = [item for item in payload["elements"] if item["type"] == "way"]
    if not ways or any(len(item["nodes"]) != len(item["geometry"]) or None in item["geometry"] for item in ways):
        raise ValueError("The sample contains no complete road geometry")
    print(f"Area: {place}. Overpass snapshot: {payload['osm3s']['timestamp_osm_base']}. Bytes: {len(body)}.")
    print(dict(collections.Counter(item["type"] for item in payload["elements"])))
    properties = {
        "posted limit": lambda tags: "maxspeed" in tags,
        "directional limit": lambda tags: "maxspeed:forward" in tags or "maxspeed:backward" in tags,
        "conditional limit": lambda tags: any(key.startswith("maxspeed") and key.endswith(":conditional") for key in tags),
        "lane markings": lambda tags: any(key.startswith("turn:lanes") for key in tags),
        "roundabout": lambda tags: tags.get("junction") == "roundabout",
    }
    for name, qualifies in properties.items():
        examples = [item["id"] for item in ways if qualifies(item.get("tags", {}))]
        print(f"{name}: {len(examples)} ways. Example OSM way IDs: {examples[:3]}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("place", nargs="?", choices=TILES, default="Olomouc")
    try:
        verify(parser.parse_args().place)
    except (URLError, TimeoutError, ValueError) as error:
        raise SystemExit(f"Live OSM check unavailable: {error}") from error
